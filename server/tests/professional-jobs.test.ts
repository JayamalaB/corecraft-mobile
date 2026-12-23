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

// Shapes copied from the real shared DB (bookings, services, customers, payments).
describe('GET /professional/jobs', () => {
  it('returns only this professional’s bookings, joined, and writes nothing', async () => {
    const db = mongoose.connection;
    const me = new mongoose.Types.ObjectId();
    const other = new mongoose.Types.ObjectId();
    const service = new mongoose.Types.ObjectId();
    const customer = new mongoose.Types.ObjectId();
    await db.collection('professionals').insertOne({ _id: me, name: 'Murugan S', phone: '9710000000' });
    await db.collection('services').insertOne({ _id: service, name: 'Biometric installation', bookingType: 'visit' });
    await db.collection('customers').insertOne({ _id: customer, name: 'Arun Textiles', phone: '9843011223' });
    const done = new Date('2026-12-20T11:00:00Z');
    const { insertedId: bookingId } = await db.collection('bookings').insertOne({
      code: 'BK1001', customer, professional: me, service, addressText: '48, Cross Cut Road', city: 'Coimbatore',
      scheduledAt: new Date('2026-12-20T08:30:00Z'), status: 'completed', customerNote: 'Near entry',
      timeline: [{ status: 'pending', byName: 'Admin', at: new Date('2026-12-19') }, { status: 'completed', byName: 'Murugan S', at: done }],
      media: [], basePrice: 1000, visitCharge: 200, taxAmount: 216, total: 1416, paymentStatus: 'paid',
    });
    await db.collection('bookings').insertOne({ code: 'BK2000', professional: other, status: 'assigned', total: 999 });
    await db.collection('payments').insertOne({ booking: bookingId, amount: 1416, commissionAmount: 141, status: 'success', gateway: 'cash' });
    const before = await db.collection('bookings').find().toArray();

    const session = await login(app, '+919710000000', 'professional');
    const res = await request(app)
      .get('/api/v1/professional/jobs')
      .set('Authorization', `Bearer ${session.accessToken}`)
      .expect(200);

    const jobs = res.body.data.jobs;
    expect(jobs).toHaveLength(1); // the other professional's booking is not included
    expect(jobs[0]).toMatchObject({
      code: 'BK1001',
      title: 'Biometric installation',
      status: 'completed',
      customerName: 'Arun Textiles',
      customerPhone: '9843011223',
      total: 1416,
      payment: { paid: 1416, refunded: 0, commission: 141, earning: 1275 },
      completedAt: done.toISOString(),
    });
    expect(await db.collection('bookings').find().toArray()).toEqual(before);
  });

  it('404 when the number has no partner profile', async () => {
    const session = await login(app, '+919000000001', 'professional');
    await request(app).get('/api/v1/professional/jobs').set('Authorization', `Bearer ${session.accessToken}`).expect(404);
  });
});
