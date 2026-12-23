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

// Admin team's Database Guide: the company rule and the money rule.
describe('Company rule', () => {
  it('company rule: only bookings, customers and payments of the professional’s own company', async () => {
    const db = mongoose.connection;
    const ours = new mongoose.Types.ObjectId();
    const theirs = new mongoose.Types.ObjectId();
    const me = new mongoose.Types.ObjectId();
    await db.collection('professionals').insertOne({ _id: me, name: 'Selvam K', phone: '9710000211', company: ours, status: 'active' });
    // Same professional id but another company's booking: must never show (defence in depth).
    await db.collection('bookings').insertMany([
      { code: 'BK-OURS', professional: me, company: ours, status: 'assigned', scheduledAt: new Date(), total: 500 },
      { code: 'BK-THEIRS', professional: me, company: theirs, status: 'assigned', scheduledAt: new Date(), total: 900 },
    ]);

    const session = await login(app, '+919710000211', 'professional');
    const res = await request(app).get('/api/v1/professional/jobs').set('Authorization', `Bearer ${session.accessToken}`).expect(200);
    expect(res.body.data.jobs.map((j: { code: string }) => j.code)).toEqual(['BK-OURS']);
  });

  it('same phone in two companies: the active record is used', async () => {
    const db = mongoose.connection;
    await db.collection('professionals').insertMany([
      { name: 'Old record', phone: '9710000322', company: new mongoose.Types.ObjectId(), status: 'suspended' },
      { name: 'Ravi Active', phone: '9710000322', company: new mongoose.Types.ObjectId(), status: 'active' },
    ]);
    const session = await login(app, '+919710000322', 'professional');
    const me = await request(app).get('/api/v1/professional/me').set('Authorization', `Bearer ${session.accessToken}`).expect(200);
    expect(me.body.data.profile.name).toBe('Ravi Active');
  });
});
