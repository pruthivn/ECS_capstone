'use strict';

const express = require('express');

const DEFAULT_PATIENTS = [
  { id: '1', name: 'John Doe', age: 30, condition: 'Healthy' },
  { id: '2', name: 'Jane Smith', age: 45, condition: 'Hypertension' }
];

function logEvent(level, event, details = {}) {
  console.log(
    JSON.stringify({
      timestamp: new Date().toISOString(),
      level,
      service: 'patient-service',
      event,
      ...details
    })
  );
}

/**
 * Builds an Express application for the Patient Service.
 * Keeps in-memory state isolated per app instance for safe unit testing.
 */
function createApp(initialPatients = DEFAULT_PATIENTS) {
  const app = express();
  const patients = initialPatients.map((patient) => ({ ...patient }));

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
      const isHealth = req.path === '/health' || req.path === '/patients/health';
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
    res.status(200).json({ status: 'OK', service: 'Patient Service' });
  };

  app.get('/health', healthHandler);
  app.get('/patients/health', healthHandler);

  app.get('/patients', (req, res) => {
    res.json({
      message: 'Patients retrieved successfully',
      count: patients.length,
      patients
    });
  });

  app.get('/patients/:id', (req, res) => {
    const patient = patients.find((p) => p.id === req.params.id);
    if (!patient) {
      return res.status(404).json({ error: 'Patient not found' });
    }
    return res.json({
      message: 'Patient found',
      patient
    });
  });

  app.post('/patients', (req, res) => {
    const { name, age, condition } = req.body || {};
    if (!name || age === undefined || age === null || age === '') {
      return res.status(400).json({ error: 'Name and age are required' });
    }

    const newPatient = {
      id: (patients.length + 1).toString(),
      name,
      age,
      condition: condition || 'Not specified'
    };
    patients.push(newPatient);

    return res.status(201).json({
      message: 'Patient added successfully',
      patient: newPatient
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
