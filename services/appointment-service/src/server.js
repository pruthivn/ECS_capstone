'use strict';

const { createApp, logEvent } = require('./app');

const port = Number(process.env.PORT) || 3001;
const app = createApp();

const server = app.listen(port, '0.0.0.0', () => {
  logEvent('INFO', 'server_started', {
    message: `Appointment service listening at http://0.0.0.0:${port}`,
    port
  });
});

function shutdown(signal) {
  logEvent('INFO', 'shutdown_initiated', { signal });
  server.close((err) => {
    if (err) {
      logEvent('ERROR', 'shutdown_error', { message: err.message });
      process.exit(1);
    }
    logEvent('INFO', 'shutdown_complete', { signal });
    process.exit(0);
  });

  // Ensure process exits before ECS Fargate stopTimeout (30s) sends SIGKILL
  setTimeout(() => {
    logEvent('WARN', 'shutdown_forced', { signal });
    process.exit(1);
  }, 10000).unref();
}

process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
