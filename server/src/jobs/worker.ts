import { startNotificationWorker } from '../modules/notifications/notification.queue.js';
import { logger } from '../shared/utils/logger.js';

export function startWorkers(): void {
  const notifWorker = startNotificationWorker();
  notifWorker.on('failed', (job, err) => {
    logger.error({ jobId: job?.id, err }, 'Notification job failed');
  });
  logger.info('Background workers started');
}
