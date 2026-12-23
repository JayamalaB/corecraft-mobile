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

// Guide: "Show only reviews with status visible."
describe('GET /professional/profile/ratings', () => {
  it('only visible reviews of this professional, with names and star breakdown', async () => {
    const db = mongoose.connection;
    const company = new mongoose.Types.ObjectId();
    const me = new mongoose.Types.ObjectId();
    const customer = new mongoose.Types.ObjectId();
    const service = new mongoose.Types.ObjectId();
    const booking = new mongoose.Types.ObjectId();
    await db.collection('professionals').insertOne({ _id: me, name: 'Murugan S', phone: '9710000000', company, status: 'active' });
    await db.collection('customers').insertOne({ _id: customer, name: 'Arun Textiles', company });
    await db.collection('services').insertOne({ _id: service, name: 'CCTV installation', company });
    await db.collection('bookings').insertOne({ _id: booking, service, company, professional: me });
    const review = (rating: number, status: string, extra: object = {}) => ({
      booking, customer, professional: me, company, rating, comment: `${rating} stars`, status, createdAt: new Date(), ...extra,
    });
    await db.collection('reviews').insertMany([
      review(5, 'visible', { createdAt: new Date('2026-12-20') }),
      review(4, 'visible', { createdAt: new Date('2026-12-21') }),
      review(5, 'visible', { createdAt: new Date('2026-12-22') }),
      review(1, 'hidden'), // hidden by the admin: never shown
      review(2, 'visible', { professional: new mongoose.Types.ObjectId() }), // someone else's
    ]);

    const session = await login(app, '+919710000000', 'professional');
    const res = await request(app).get('/api/v1/professional/profile/ratings').set('Authorization', `Bearer ${session.accessToken}`).expect(200);

    expect(res.body.data).toMatchObject({ count: 3, average: 4.7, starCounts: [2, 1, 0, 0, 0] });
    expect(res.body.data.reviews.map((r: { rating: number }) => r.rating)).toEqual([5, 4, 5]); // newest first
    expect(res.body.data.reviews[0]).toMatchObject({ customerName: 'Arun Textiles', service: 'CCTV installation', comment: '5 stars' });
  });
});
