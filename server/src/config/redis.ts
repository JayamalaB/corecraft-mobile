import { Redis } from 'ioredis';
import { env } from './env.js';
import { logger } from '../shared/utils/logger.js';

let redisClient: Redis | null = null;

export function getRedis(): Redis {
  if (!redisClient) {
    redisClient = new Redis(env.REDIS_URL, {
      maxRetriesPerRequest: null,
      lazyConnect: true,
      retryStrategy: () => null, // don't retry — log once and move on
    });
    redisClient.on('error', (err) => {
      if ((err as NodeJS.ErrnoException).code === 'ECONNREFUSED') {
        logger.warn('Redis unavailable — rate limiting and queues disabled');
        redisClient?.disconnect();
      } else {
        logger.error({ err }, 'Redis error');
      }
    });
    redisClient.on('connect', () => logger.info('Redis connected'));
  }
  return redisClient;
}

export async function disconnectRedis(): Promise<void> {
  if (redisClient) {
    await redisClient.quit().catch(() => {});
    redisClient = null;
    logger.info('Redis disconnected');
  }
}
