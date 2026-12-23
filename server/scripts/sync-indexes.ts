// Makes the database indexes match the Mongoose schemas.
// Mongoose creates new indexes on its own, but never removes old ones,
// so run this after an index change:  npm run db:sync-indexes
import 'dotenv/config';
import mongoose from 'mongoose';
import { User } from '../src/modules/users/user.model.js';

async function syncIndexes(): Promise<void> {
  const uri = process.env.MONGO_URI;
  if (!uri) throw new Error('MONGO_URI is not set (check server/.env)');

  await mongoose.connect(uri);

  // syncIndexes() drops indexes that are no longer in the schema
  // and creates the ones that are missing. It returns the dropped names.
  const dropped = await User.syncIndexes();
  console.log(`users: dropped [${dropped.join(', ') || 'none'}]`);

  await mongoose.disconnect();
}

syncIndexes().catch((err: unknown) => {
  console.error('Index sync failed:', err);
  process.exit(1);
});
