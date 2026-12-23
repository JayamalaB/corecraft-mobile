import mongoose from 'mongoose';
import { env } from './env.js';
import { logger } from '../shared/utils/logger.js';

export async function connectDB(): Promise<void> {
  mongoose.set('strictQuery', true);
  // On the VPS the database is shared with the admin panel, which owns its structure.
  // So outside local development/tests we never create indexes or collections —
  // our code adapts to the database as it is.
  const isLocal = env.NODE_ENV === 'development' || env.NODE_ENV === 'test';
  await mongoose.connect(env.MONGO_URI, { autoIndex: isLocal, autoCreate: isLocal });
  logger.info({ uri: env.MONGO_URI.replace(/\/\/.*@/, '//***@') }, 'MongoDB connected');
}

export async function disconnectDB(): Promise<void> {
  await mongoose.disconnect();
  logger.info('MongoDB disconnected');
}
