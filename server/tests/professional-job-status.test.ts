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

// The app's first write to the shared DB. Admin team's guide: assigned → in_progress →
// completed, the professional starts and finishes the job, every change adds a timeline entry.
describe('POST /professional/jobs/:id/status', () => {
  it('starts and finishes a job; changes only status, updatedAt and timeline', async () => {
    const db = mongoose.connection;
    const company = new mongoose.Types.ObjectId();
    const me = new mongoose.Types.ObjectId();
    await db.collection('professionals').insertOne({ _id: me, name: 'Murugan S', phone: '9710000000', company, status: 'active' });
    const original = {
      code: 'BK-00012', professional: me, company, status: 'assigned', total: 748.12, paymentStatus: 'unpaid',
      customerNote: 'Gate code 1234', updatedAt: new Date('2026-12-01'),
      timeline: [{ status: 'pending', note: 'Booked', byName: 'Customer', at: new Date('2026-12-01') }, { status: 'assigned', byName: 'Admin', at: new Date('2026-12-02') }],
    };
    const { insertedId } = await db.collection('bookings').insertOne({ ...original });
    // Someone else's booking (same company): must be untouchable.
    await db.collection('bookings').insertOne({ code: 'BK-00099', professional: new mongoose.Types.ObjectId(), company, status: 'assigned' });

    const session = await login(app, '+919710000000', 'professional');
    const post = (id: string, body: object) =>
      request(app).post(`/api/v1/professional/jobs/${id}/status`).set('Authorization', `Bearer ${session.accessToken}`).send(body);

    // Skipping a step is refused.
    await post('BK-00012', { status: 'completed' }).expect(422);
    // Not my booking → not found (no hint that it exists).
    await post('BK-00099', { status: 'in_progress' }).expect(404);
    // Only the two allowed statuses.
    await post('BK-00012', { status: 'cancelled' }).expect(400);

    const started = await post('BK-00012', { status: 'in_progress' }).expect(200);
    expect(started.body.data.status).toBe('in_progress');
    // Finishing works with the database id too.
    await post(String(insertedId), { status: 'completed', note: 'All 4 cameras working' }).expect(200);
    // Doing it again is refused (already completed).
    await post('BK-00012', { status: 'completed' }).expect(422);

    const after = await db.collection('bookings').findOne({ _id: insertedId });
    expect(after!.status).toBe('completed');
    // Timeline: only appended, in the admin panel's shape.
    expect(after!.timeline).toHaveLength(4);
    expect(after!.timeline.slice(0, 2)).toEqual(original.timeline);
    expect(after!.timeline[2]).toMatchObject({ status: 'in_progress', byName: 'Murugan S' });
    expect(after!.timeline[3]).toMatchObject({ status: 'completed', byName: 'Murugan S', note: 'All 4 cameras working' });
    expect(after!.timeline[3].at).toBeInstanceOf(Date);
    expect(after!.updatedAt.getTime()).toBeGreaterThan(original.updatedAt.getTime());
    // Nothing else changed (price, payment, note, links).
    const { status: _s, updatedAt: _u, timeline: _t, _id, ...rest } = after!;
    const { status: _s0, updatedAt: _u0, timeline: _t0, ...restBefore } = original;
    expect(rest).toEqual(restBefore);
    // The other booking is untouched.
    expect((await db.collection('bookings').findOne({ code: 'BK-00099' }))!.status).toBe('assigned');
  });

  it('a suspended partner cannot change jobs', async () => {
    const db = mongoose.connection;
    const me = new mongoose.Types.ObjectId();
    await db.collection('professionals').insertOne({ _id: me, name: 'Old', phone: '9710000655', status: 'suspended' });
    await db.collection('bookings').insertOne({ code: 'BK-00200', professional: me, status: 'assigned' });
    const session = await login(app, '+919710000655', 'professional');
    await request(app)
      .post('/api/v1/professional/jobs/BK-00200/status')
      .set('Authorization', `Bearer ${session.accessToken}`)
      .send({ status: 'in_progress' })
      .expect(403);
    expect((await db.collection('bookings').findOne({ code: 'BK-00200' }))!.status).toBe('assigned');
  });
});
