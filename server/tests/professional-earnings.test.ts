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

// Admin team's Database Guide: owed = paid − refunds − commission − payouts.
describe('GET /professional/earnings', () => {
  it('owed = paid − refunds − commission − payouts (guide rule), several payments per booking', async () => {
    const db = mongoose.connection;
    const company = new mongoose.Types.ObjectId();
    const me = new mongoose.Types.ObjectId();
    const booking = new mongoose.Types.ObjectId();
    await db.collection('professionals').insertOne({ _id: me, name: 'Kumar', phone: '9710000433', company, status: 'active' });
    await db.collection('payments').insertMany([
      // Part payment now, the rest later, one partly refunded, one failed (ignored).
      { booking, professional: me, company, amount: 1000, commissionAmount: 150, refundAmount: 0, status: 'success' },
      { booking, professional: me, company, amount: 500, commissionAmount: 75, refundAmount: 100, status: 'partially_refunded' },
      { booking, professional: me, company, amount: 700, commissionAmount: 105, refundAmount: 0, status: 'failed' },
      // Another company's payment for the same professional id: never counted.
      { booking, professional: me, company: new mongoose.Types.ObjectId(), amount: 9999, commissionAmount: 0, status: 'success' },
    ]);
    await db.collection('payouts').insertOne({ professional: me, company, amount: 600, method: 'upi', reference: 'UTR123', paidAt: new Date() });

    const session = await login(app, '+919710000433', 'professional');
    const res = await request(app).get('/api/v1/professional/earnings').set('Authorization', `Bearer ${session.accessToken}`).expect(200);
    expect(res.body.data).toMatchObject({ paid: 1500, refunded: 100, commission: 225, earning: 1175, paidOut: 600, owed: 575 });
    expect(res.body.data.payouts).toHaveLength(1);
  });
});

describe('money rounding', () => {
  it('sums are rounded to paise (no 3832.6400000000003)', async () => {
    const db = mongoose.connection;
    const company = new mongoose.Types.ObjectId();
    const me = new mongoose.Types.ObjectId();
    await db.collection('professionals').insertOne({ _id: me, name: 'Paise', phone: '9710000544', company, status: 'active' });
    // Real values from Murugan's pending payments: 1916.32 + 1916.32 = 3832.6400000000003 in JavaScript.
    await db.collection('payments').insertMany([
      { professional: me, company, amount: 0.1, commissionAmount: 0, refundAmount: 0, status: 'success' },
      { professional: me, company, amount: 0.2, commissionAmount: 0, refundAmount: 0, status: 'success' },
    ]);
    const session = await login(app, '+919710000544', 'professional');
    const res = await request(app).get('/api/v1/professional/earnings').set('Authorization', `Bearer ${session.accessToken}`).expect(200);
    expect(res.body.data.paid).toBe(0.3); // plain JavaScript gives 0.30000000000000004
  });
});
