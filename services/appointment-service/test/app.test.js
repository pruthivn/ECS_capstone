'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const { once } = require('node:events');
const { createApp } = require('../src/app');

function request(server, method, path, body) {
  return new Promise((resolve, reject) => {
    const address = server.address();
    const payload = body ? JSON.stringify(body) : null;
    const req = http.request(
      {
        hostname: '127.0.0.1',
        port: address.port,
        path,
        method,
        headers: payload
          ? {
              'Content-Type': 'application/json',
              'Content-Length': Buffer.byteLength(payload)
            }
          : {}
      },
      (res) => {
        let data = '';
        res.on('data', (chunk) => {
          data += chunk;
        });
        res.on('end', () => {
          resolve({
            status: res.statusCode,
            headers: res.headers,
            body: data ? JSON.parse(data) : null
          });
        });
      }
    );
    req.on('error', reject);
    if (payload) {
      req.write(payload);
    }
    req.end();
  });
}

test('Appointment Service endpoints behave as expected', async (t) => {
  const app = createApp();
  const server = app.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => server.close());

  await t.test('GET /health and /appointments/health return 200 OK', async () => {
    for (const path of ['/health', '/appointments/health']) {
      const res = await request(server, 'GET', path);
      assert.equal(res.status, 200);
      assert.deepEqual(res.body, { status: 'OK', service: 'Appointment Service' });
      assert.equal(res.headers['x-content-type-options'], 'nosniff');
      assert.equal(res.headers['x-frame-options'], 'DENY');
    }
  });

  await t.test('GET /appointments returns initial seed list', async () => {
    const res = await request(server, 'GET', '/appointments');
    assert.equal(res.status, 200);
    assert.equal(res.body.count, 2);
    assert.equal(res.body.appointments.length, 2);
  });

  await t.test('GET /appointments/patient/:patientId filters appointments', async () => {
    const found = await request(server, 'GET', '/appointments/patient/1');
    assert.equal(found.status, 200);
    assert.equal(found.body.appointments.length, 1);

    const missing = await request(server, 'GET', '/appointments/patient/999');
    assert.equal(missing.status, 404);
  });

  await t.test('GET /appointments/:id handles found and missing IDs', async () => {
    const found = await request(server, 'GET', '/appointments/2');
    assert.equal(found.status, 200);
    assert.equal(found.body.appointment.doctor, 'Dr. Johnson');

    const missing = await request(server, 'GET', '/appointments/999');
    assert.equal(missing.status, 404);
    assert.equal(missing.body.error, 'Appointment not found');
  });

  await t.test('POST /appointments validates input and creates an appointment', async () => {
    const invalid = await request(server, 'POST', '/appointments', { patientId: '1' });
    assert.equal(invalid.status, 400);

    const created = await request(server, 'POST', '/appointments', {
      patientId: '1',
      date: '2026-12-20',
      time: '09:30',
      doctor: 'Dr. Patel'
    });
    assert.equal(created.status, 201);
    assert.equal(created.body.appointment.id, '3');
    assert.equal(created.body.appointment.doctor, 'Dr. Patel');
  });
});
