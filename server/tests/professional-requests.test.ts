import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import mongoose from 'mongoose';
import type { Express } from 'express';
import { createApp } from '../src/app.js';
import { env } from '../src/config/env.js';
import { login } from './helpers/login.js';

let app: Express;

beforeAll(() => {
  app = createApp();
});

const { ObjectId } = mongoose.Types;

/** Live DB shape (31 Dec): no company fields; skills are category ids. */
async function seed(phone: string) {
  const db = mongoose.connection;
  const cctv = new ObjectId();
  const network = new ObjectId();
  const electrical = new ObjectId();
  await db.collection('categories').insertMany([
    { _id: cctv, name: 'CCTV', slug: `cctv-${phone}`, isActive: true },
    { _id: network, name: 'Network', slug: `network-${phone}`, isActive: true },
    { _id: electrical, name: 'Electrical', slug: `electrical-${phone}`, isActive: true },
  ]);
  await db.collection('serviceareas').insertMany([
    { city: 'Pollachi', state: 'Tamil Nadu', zones: [], isActive: true },
    { city: 'Coimbatore', state: 'Tamil Nadu', zones: [], isActive: true },
  ]);
  const original = {
    name: 'Murugan S', phone, email: 'murugan@example.com', city: 'Pollachi', experienceYears: 2,
    skills: [cctv, network], status: 'active', isAvailable: true, documents: [],
    rating: { avg: 4.5, count: 2 }, updatedAt: new Date('2026-12-01'),
  };
  const { insertedId } = await db.collection('professionals').insertOne({ ...original });
  return { cctv, network, electrical, original, id: insertedId };
}

describe('Profile and skill changes wait for the CoreCraft team (partnerrequests)', () => {
  it('sends only real changes, never touches the record, one waiting at a time, cancel and reject', async () => {
    const db = mongoose.connection;
    const ids = await seed('9710000000');
    const session = await login(app, '+919710000000', 'professional');
    const auth = { Authorization: `Bearer ${session.accessToken}` };
    const send = (body: object) => request(app).post('/api/v1/professional/profile-request').set(auth).send(body);
    const latest = () => request(app).get('/api/v1/professional/profile-request').set(auth).expect(200);

    expect((await latest()).body.data).toEqual({ enabled: true, request: null });

    // Refused: nothing changed, values not in the lists, fields the app may never send.
    await send({ name: 'Murugan S' }).expect(400);
    await send({ city: 'Chennai' }).expect(400);
    await send({ skills: [String(new ObjectId())] }).expect(400);
    await send({ skills: [] }).expect(400);
    await send({ status: 'active' }).expect(400);
    await send({ phone: '9000000000' }).expect(400);
    await send({ email: 'not-an-email' }).expect(400);
    expect(await db.collection('partnerrequests').countDocuments()).toBe(0);

    // A real request: same name (dropped), new email, experience and skills.
    const res = await send({
      name: 'Murugan S',
      email: 'Murugan.S@Gmail.com',
      experienceYears: 3,
      city: 'pollachi', // same city, any case → not a change
      skills: [String(ids.cctv), String(ids.electrical)],
    }).expect(201);
    expect(res.body.data.request).toMatchObject({
      status: 'pending',
      rejectReason: null,
      changes: [
        { field: 'email', label: 'Email', from: 'murugan@example.com', to: 'murugan.s@gmail.com' },
        { field: 'experienceYears', label: 'Experience (years)', from: 2, to: 3 },
        { field: 'skills', label: 'Skills', from: 'CCTV, Network', to: 'CCTV, Electrical' },
      ],
    });

    // The ticket holds exact values for the admin panel to copy on Approve.
    const tickets = await db.collection('partnerrequests').find().toArray();
    expect(tickets).toHaveLength(1);
    expect(tickets[0]).toEqual({
      _id: expect.any(ObjectId),
      professional: ids.id,
      type: 'profile_change',
      changes: {
        email: { from: 'murugan@example.com', to: 'murugan.s@gmail.com' },
        experienceYears: { from: 2, to: 3 },
        skills: { from: [ids.cctv, ids.network], to: [ids.cctv, ids.electrical] },
      },
      status: 'pending',
      createdAt: expect.any(Date),
      updatedAt: expect.any(Date),
    });

    // The partner's real record is untouched until the admin approves.
    const { _id, ...stored } = (await db.collection('professionals').findOne({ _id: ids.id }))!;
    expect(stored).toEqual(ids.original);

    // One waiting request at a time.
    await send({ bio: 'CCTV for shops' }).expect(409);
    expect((await latest()).body.data.request.status).toBe('pending');

    // The admin rejects it in the panel (status + reason + who/when, like documents).
    await db.collection('partnerrequests').updateOne(
      { _id: tickets[0]!._id },
      { $set: { status: 'rejected', rejectReason: 'Send your new certificate first', reviewedBy: new ObjectId(), reviewedAt: new Date() } },
    );
    const rejected = (await latest()).body.data.request;
    expect(rejected).toMatchObject({ status: 'rejected', rejectReason: 'Send your new certificate first' });
    expect(rejected.reviewedAt).toBeTruthy();
    expect(JSON.stringify(rejected)).not.toContain('reviewedBy'); // never the admin's id

    // Now a new one can be sent, and withdrawn (kept as "cancelled", never deleted).
    await send({ bio: 'CCTV for shops' }).expect(201);
    const cancelled = await request(app).delete('/api/v1/professional/profile-request').set(auth).expect(200);
    expect(cancelled.body.data.request.status).toBe('cancelled');
    await request(app).delete('/api/v1/professional/profile-request').set(auth).expect(404);
    expect(await db.collection('partnerrequests').countDocuments()).toBe(2);
  });

  it('is off on the live server until PARTNER_REQUESTS=on: nothing is written', async () => {
    const db = mongoose.connection;
    await seed('9710000001');
    const session = await login(app, '+919710000001', 'professional');
    const auth = { Authorization: `Bearer ${session.accessToken}` };
    const saved = env.PARTNER_REQUESTS;
    env.PARTNER_REQUESTS = 'off';
    try {
      const got = await request(app).get('/api/v1/professional/profile-request').set(auth).expect(200);
      expect(got.body.data).toEqual({ enabled: false, request: null });
      const sent = await request(app).post('/api/v1/professional/profile-request').set(auth).send({ bio: 'Hello' }).expect(503);
      expect(sent.body.error.code).toBe('REQUESTS_OFF');
      expect(await db.collection('partnerrequests').countDocuments()).toBe(0);
    } finally {
      env.PARTNER_REQUESTS = saved;
    }
  });
});
