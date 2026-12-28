import { createApp } from './app.ts';
import { config } from './config.ts';
import { db } from './db.ts';
import { scheduleCleanup } from './jobs/cleanup.ts';
import { prepareStorage } from './lib/storage.ts';
import { logger } from './logger.ts';

await prepareStorage();
await db.$connect();

const server = createApp().listen(config.PORT, () => logger.info({ port: config.PORT }, 'API started'));
// Uploads over weak mobile networks are slow; Nginx enforces the outer limits.
server.requestTimeout = 180_000;
const cleanup = scheduleCleanup();

function shutDown(signal: string): void {
  logger.info({ signal }, 'shutting down');
  clearInterval(cleanup);
  setTimeout(() => process.exit(1), 25_000).unref();
  server.close(() => {
    void db.$disconnect().finally(() => process.exit(0));
  });
  server.closeIdleConnections();
}
process.on('SIGTERM', shutDown);
process.on('SIGINT', shutDown);
