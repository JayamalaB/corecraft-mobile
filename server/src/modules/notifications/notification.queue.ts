import { Queue, Worker } from 'bullmq';
import { getRedis } from '../../config/redis.js';
import { logger } from '../../shared/utils/logger.js';

export interface NotificationJob {
  type: 'otp' | 'booking_update' | 'quotation' | 'assignment';
  userId: string;
  payload: Record<string, unknown>;
}

let notificationQueue: Queue<NotificationJob> | null = null;

export function getNotificationQueue(): Queue<NotificationJob> {
  if (!notificationQueue) {
    notificationQueue = new Queue<NotificationJob>('notifications', {
      connection: getRedis(),
      defaultJobOptions: { attempts: 3, backoff: { type: 'exponential', delay: 5000 } },
    });
  }
  return notificationQueue;
}

// TODO: Implement real notification dispatch (FCM push + in-app)
export function startNotificationWorker(): Worker<NotificationJob> {
  return new Worker<NotificationJob>(
    'notifications',
    async (job) => {
      logger.info({ jobId: job.id, type: job.data.type }, '[NOTIFICATION WORKER stub] processing job');
      // TODO: dispatch via pushProvider or in-app notification model
    },
    { connection: getRedis() },
  );
}
