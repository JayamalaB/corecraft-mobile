import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import mongoose from 'mongoose';
import type { Express } from 'express';
import { createApp } from '../src/app.js';
import { login } from './helpers/login.js';

let app: Express;

beforeAll(() => {
  app = createApp();
});

// Shape copied from the real shared DB (Murugan S): skills are ids of other collections,
// rating is { avg, count }, documents carry ID numbers.
describe('GET /professional/me with an admin-panel record', () => {
  it('adds skill names, masks document numbers and never changes the stored record', async () => {
    const db = mongoose.connection;
    const sub = new mongoose.Types.ObjectId();
    const cat = new mongoose.Types.ObjectId();
    await db.collection('subcategories').insertOne({ _id: sub, name: 'CCTV installation' });
    await db.collection('categories').insertOne({ _id: cat, name: 'Security' });
    const { insertedId } = await db.collection('professionals').insertOne({
      name: 'Murugan S',
      phone: '9710000000',
      skills: [sub, cat],
      documents: [{ docType: 'aadhaar', number: '123456789012', status: 'verified' }],
      rating: { avg: 4.6, count: 12 },
      workingDays: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
    });
    const before = await db.collection('professionals').findOne({ _id: insertedId });

    const session = await login(app, '+919710000000', 'professional');
    const me = await request(app)
      .get('/api/v1/professional/me')
      .set('Authorization', `Bearer ${session.accessToken}`)
      .expect(200);

    const profile = me.body.data.profile;
    expect(profile.skillNames).toEqual(['CCTV installation', 'Security']);
    expect(profile.documents[0].number).toBe('••••9012');
    expect(profile.rating).toEqual({ avg: 4.6, count: 12 });

    // Read only: the shared record is exactly as before.
    const after = await db.collection('professionals').findOne({ _id: insertedId });
    expect(after).toEqual(before);
  });
});
