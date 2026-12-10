import 'dotenv/config';
import { createServer } from 'http';
import { createApp } from './app.js';
import { connectDB, disconnectDB } from './config/db.js';
import { getRedis, disconnectRedis } from './config/redis.js';
import { createSocketServer } from './sockets/index.js';
import { startWorkers } from './jobs/worker.js';
import { env } from './config/env.js';
import { logger } from './shared/utils/logger.js';

async function main() {
  await connectDB();
  getRedis().connect().catch(() => {}); // lazy connect — ignore initial error; will retry

  const app = createApp();
  const httpServer = createServer(app);
  createSocketServer(httpServer);
  startWorkers();

  httpServer.listen(env.PORT, () => {
    logger.info({ port: env.PORT, env: env.NODE_ENV }, 'CoreCraft API server started');
    logger.info(`Docs: http://localhost:${env.PORT}/api/docs`);
  });

  const shutdown = async (signal: string) => {
    logger.info({ signal }, 'Graceful shutdown initiated');
    httpServer.close(async () => {
      await disconnectDB();
      await disconnectRedis();
      logger.info('Shutdown complete');
      process.exit(0);
    });
    setTimeout(() => process.exit(1), 10_000);
  };

  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));
}

main().catch((err) => {
  logger.error({ err }, 'Failed to start server');
  process.exit(1);
});
