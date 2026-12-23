/**
 * Shows which database MONGO_URI points to and what is stored in it.
 * Usage: npm run db:report
 *
 * Handy after switching MONGO_URI (e.g. local → MongoDB Atlas) to confirm the server
 * talks to the right database and that data is really being saved there.
 */
import 'dotenv/config';
import mongoose from 'mongoose';

const uri = process.env.MONGO_URI;
if (!uri) {
  console.error('MONGO_URI is not set (check server/.env).');
  process.exit(1);
}

// Never print the password: keep only the host part of the address.
const host = uri.replace(/^mongodb(\+srv)?:\/\/([^@]*@)?/, '').split(/[/?]/)[0];
const isCloud = uri.startsWith('mongodb+srv://') || host.includes('mongodb.net');

async function main(): Promise<void> {
  await mongoose.connect(uri!, { serverSelectionTimeoutMS: 10_000 });
  const db = mongoose.connection.db!;

  console.log(`Connected to: ${host} (${isCloud ? 'CLOUD — MongoDB Atlas' : 'LOCAL — this computer'})`);
  console.log(`Database:     ${db.databaseName}\n`);

  const collections = await db.listCollections().toArray();
  if (collections.length === 0) {
    console.log('No collections yet — nothing has been saved to this database.');
  }
  for (const { name } of collections.sort((a, b) => a.name.localeCompare(b.name))) {
    const count = await db.collection(name).countDocuments();
    console.log(`  ${name.padEnd(24)} ${count} document(s)`);
  }

  // The newest users show whether logins from the app are landing here.
  if (collections.some((c) => c.name === 'users')) {
    const latest = await db
      .collection('users')
      .find({}, { projection: { phone: 1, role: 1, createdAt: 1 } })
      .sort({ createdAt: -1 })
      .limit(5)
      .toArray();
    console.log('\nNewest users:');
    for (const user of latest) {
      // Mask the middle of the number: +91 98•••••210
      const phone = String(user.phone ?? '').replace(/^(\+\d{4})\d+(\d{3})$/, '$1•••••$2');
      console.log(`  ${phone.padEnd(18)} ${String(user.role).padEnd(13)} ${user.createdAt?.toISOString?.() ?? ''}`);
    }
  }
}

main()
  .catch((err: Error) => {
    console.error(`Could not connect: ${err.message}`);
    if (isCloud) {
      console.error('For Atlas, check: Network Access allows your IP, and the user/password in MONGO_URI.');
    }
    process.exitCode = 1;
  })
  .finally(() => mongoose.disconnect());
