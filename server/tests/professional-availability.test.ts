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

// Guide: isAvailable is "the professional's own on/off switch".
describe('PUT /professional/availability', () => {
  it('switches Online/Offline and changes nothing else', async () => {
    const db = mongoose.connection;
    const company = new mongoose.Types.ObjectId();
    const original = {
      name: 'Murugan S', phone: '9710000000', company, status: 'active', isAvailable: true,
      workingDays: ['Mon', 'Tue'], workingFrom: '09:00', workingTo: '18:00', rating: { avg: 4.6, count: 12 },
      updatedAt: new Date('2026-12-01'),
    };
    const { insertedId } = await db.collection('professionals').insertOne({ ...original });
    const other = await db.collection('professionals').insertOne({ name: 'Other', phone: '9710000999', company, isAvailable: true });

    const session = await login(app, '+919710000000', 'professional');
    const put = (body: object) =>
      request(app).put('/api/v1/professional/availability').set('Authorization', `Bearer ${session.accessToken}`).send(body);

    await put({ isAvailable: 'no' }).expect(400);
    // Only isAvailable may be sent (no sneaking in other fields).
    await put({ isAvailable: false, status: 'active', rating: 5 }).expect(400);

    const res = await put({ isAvailable: false }).expect(200);
    expect(res.body.data).toEqual({ isAvailable: false });

    const after = await db.collection('professionals').findOne({ _id: insertedId });
    expect(after!.isAvailable).toBe(false);
    expect(after!.updatedAt.getTime()).toBeGreaterThan(original.updatedAt.getTime());
    const { isAvailable: _a, updatedAt: _u, _id, ...rest } = after!;
    const { isAvailable: _a0, updatedAt: _u0, ...restBefore } = original;
    expect(rest).toEqual(restBefore);
    // Another professional is untouched.
    expect((await db.collection('professionals').findOne({ _id: other.insertedId }))!.isAvailable).toBe(true);

    await put({ isAvailable: true }).expect(200);
    expect((await db.collection('professionals').findOne({ _id: insertedId }))!.isAvailable).toBe(true);
  });
});
