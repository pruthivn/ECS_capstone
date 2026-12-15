'use strict';

const express = require('express');

const DEFAULT_APPOINTMENTS = [
  { id: '1', patientId: '1', date: '2023-06-15', time: '10:00', doctor: 'Dr. Smith' },
  { id: '2', patientId: '2', date: '2023-06-16', time: '14:30', doctor: 'Dr. Johnson' }
];

function logEvent(level, event, details = {}) {
  console.log(
    JSON.stringify({
      timestamp: new Date().toISOString(),
      level,
      service: 'appointment-service',
      event,
      ...details
    })
  );
}

/**
 * Builds an Express application for the Appointment Service.
 * Keeps in-memory state isolated per app instance for safe unit testing.
 */
function createApp(initialAppointments = DEFAULT_APPOINTMENTS) {
  const app = express();
  const appointments = initialAppointments.map((appointment) => ({ ...appointment }));

  app.disable('x-powered-by');

  app.use((req, res, next) => {
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    res.setHeader('Cache-Control', 'no-store');
    res.setHeader('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
    next();
  });

  app.use((req, res, next) => {
    const startNs = process.hrtime.bigint();
    res.on('finish', () => {
      const isHealth = req.path === '/health' || req.path === '/appointments/health';
      if (isHealth && res.statusCode < 400 && process.env.LOG_HEALTH_CHECKS !== 'true') {
        return;
      }
      const durationMs = Number(process.hrtime.bigint() - startNs) / 1e6;
      logEvent(res.statusCode >= 500 ? 'ERROR' : 'INFO', 'http_request', {
        method: req.method,
        path: req.originalUrl,
        statusCode: res.statusCode,
        durationMs: Number(durationMs.toFixed(2))
      });
    });
    next();
  });

  app.use(express.json({ limit: '100kb' }));

  const healthHandler = (req, res) => {
    res.status(200).json({ status: 'OK', service: 'Appointment Service' });
  };

  app.get('/health', healthHandler);
  app.get('/appointments/health', healthHandler);

  app.get('/appointments', (req, res) => {
    res.json({
      message: 'Appointments retrieved successfully',
      count: appointments.length,
      appointments
    });
  });

  app.get('/appointments/patient/:patientId', (req, res) => {
    const { patientId } = req.params;
    const patientAppointments = appointments.filter((appt) => appt.patientId === patientId);
    if (patientAppointments.length === 0) {
      return res.status(404).json({ message: `No appointments found for patient ${patientId}` });
    }
    return res.json({
      message: `Found ${patientAppointments.length} appointment(s) for patient ${patientId}`,
      appointments: patientAppointments
    });
  });

  app.get('/appointments/:id', (req, res) => {
    const appointment = appointments.find((a) => a.id === req.params.id);
    if (!appointment) {
      return res.status(404).json({ error: 'Appointment not found' });
    }
    return res.json({
      message: 'Appointment found',
      appointment
    });
  });

  app.post('/appointments', (req, res) => {
    const { patientId, date, time, doctor } = req.body || {};
    if (!patientId || !date || !time || !doctor) {
      return res
        .status(400)
        .json({ error: 'Patient ID, date, time, and doctor are required' });
    }

    const newAppointment = {
      id: (appointments.length + 1).toString(),
      patientId,
      date,
      time,
      doctor
    };
    appointments.push(newAppointment);

    return res.status(201).json({
      message: 'Appointment scheduled successfully',
      appointment: newAppointment
    });
  });

  app.use((req, res) => {
    res.status(404).json({ error: 'Route not found' });
  });

  app.use((err, req, res, _next) => {
    if (err.type === 'entity.parse.failed') {
      return res.status(400).json({ error: 'Invalid JSON payload' });
    }
    logEvent('ERROR', 'unhandled_error', { message: err.message });
    return res.status(500).json({ error: 'Internal server error' });
  });

  return app;
}

module.exports = { createApp, logEvent };
