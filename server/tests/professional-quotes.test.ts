import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import mongoose from 'mongoose';
import type { Express } from 'express';
import { createApp } from '../src/app.js';
import { login } from './helpers/login.js';

let app: Express;
const id = () => new mongoose.Types.ObjectId();

beforeAll(() => {
  app = createApp();
});

/** Murugan (CCTV) and enquiries: open, quoted by a rival, accepted, and another skill. */
async function seed(phone: string, proExtra: Record<string, unknown> = {}) {
  const db = mongoose.connection;
  const me = id();
  const rival = id();
  const cctv = id();
  const cctvService = id();
  const networkService = id();
  await db.collection('professionals').insertOne({
    _id: me, name: 'Murugan S', phone, status: 'active', isAvailable: true, city: 'Pollachi', skills: [cctv], ...proExtra,
  });
  await db.collection('services').insertMany([
    { _id: cctvService, name: 'Multi-camera Site Project', category: cctv, bookingType: 'enquiry' },
    { _id: networkService, name: 'Office Network Cabling', category: id(), bookingType: 'enquiry' },
  ]);
  const rivalQuote = {
    _id: id(), professional: rival, amount: 9999, message: 'rival', etaDays: 2, customerStatus: 'pending', flagged: true,
    createdAt: new Date('2026-12-01'),
  };
  const enquiry = (code: string, extra: object = {}) => ({
    _id: id(), code, customer: id(), service: cctvService, title: code, description: 'details', city: 'Pollachi', media: [],
    status: 'open', quotes: [], createdAt: new Date(), ...extra,
  });
  const open = enquiry('EN-OPEN');
  const quoted = enquiry('EN-QUOTED', { status: 'quoted', quotes: [rivalQuote] });
  const accepted = enquiry('EN-ACCEPTED', { status: 'accepted' });
  const otherSkill = enquiry('EN-NETWORK', { service: networkService });
  await db.collection('enquiries').insertMany([open, quoted, accepted, otherSkill]);
  return { me, rivalQuote, open: open._id, quoted: quoted._id, accepted: accepted._id, otherSkill: otherSkill._id };
}

const find = (_id: mongoose.Types.ObjectId) => mongoose.connection.collection('enquiries').findOne({ _id });

describe('POST/PUT /professional/enquiries/:id/quote', () => {
  it('sends one quote in the admin format, fixes it while pending, then locks once the customer decides', async () => {
    const s = await seed('9710000000');
    const session = await login(app, '+919710000000', 'professional');
    const auth = { Authorization: `Bearer ${session.accessToken}` };
    const url = (e: mongoose.Types.ObjectId) => `/api/v1/professional/enquiries/${e}/quote`;
    const good = { amount: 14000, etaDays: 3, message: '  Includes 4 cameras + DVR  ' };

    // Refused inputs.
    await request(app).post(url(s.open)).set(auth).send({ amount: 0, etaDays: 3 }).expect(400);
    await request(app).post(url(s.open)).set(auth).send({ amount: 14000.5, etaDays: 3 }).expect(400);
    await request(app).post(url(s.open)).set(auth).send({ amount: 14000, etaDays: 0 }).expect(400);
    await request(app).post(url(s.open)).set(auth).send({ ...good, customerStatus: 'approved' }).expect(400);
    await request(app).post(url(s.otherSkill)).set(auth).send(good).expect(404);
    await request(app).post(url(s.accepted)).set(auth).send(good).expect(409);
    await request(app).post('/api/v1/professional/enquiries/not-an-id/quote').set(auth).send(good).expect(404);

    // Send: 201 + the list, with my quote on it.
    const sent = await request(app).post(url(s.open)).set(auth).send(good).expect(201);
    const mine = sent.body.data.enquiries.find((e: { code: string }) => e.code === 'EN-OPEN');
    expect(mine.myQuote).toMatchObject({ amount: 14000, etaDays: 3, message: 'Includes 4 cameras + DVR', customerStatus: 'pending' });

    // Stored exactly in the admin panel's format; open → quoted.
    const after = await find(s.open);
    expect(after!.status).toBe('quoted');
    expect(after!.quotes).toHaveLength(1);
    const q = after!.quotes[0];
    expect(Object.keys(q).sort()).toEqual(
      ['_id', 'amount', 'createdAt', 'customerStatus', 'etaDays', 'flagged', 'message', 'professional'].sort(),
    );
    expect(q).toMatchObject({ amount: 14000, etaDays: 3, message: 'Includes 4 cameras + DVR', customerStatus: 'pending', flagged: false });
    expect(String(q.professional)).toBe(String(s.me));

    // One per partner.
    const again = await request(app).post(url(s.open)).set(auth).send(good).expect(409);
    expect(again.body.error.message).toContain('already sent a quote');
    expect((await find(s.open))!.quotes).toHaveLength(1);

    // Quote on an enquiry another partner already quoted: theirs stays untouched, status stays quoted.
    await request(app).post(url(s.quoted)).set(auth).send({ amount: 12000, etaDays: 2 }).expect(201);
    const both = await find(s.quoted);
    expect(both!.status).toBe('quoted');
    expect(both!.quotes).toHaveLength(2);
    expect(both!.quotes[0]).toEqual(s.rivalQuote);
    expect(both!.quotes[1]).toMatchObject({ amount: 12000, etaDays: 2, message: '' });

    // Fix my quote while pending: only my amount/days/message change.
    const fixed = await request(app).put(url(s.quoted)).set(auth).send({ amount: 12500, etaDays: 4, message: 'With cabling' }).expect(200);
    expect(fixed.body.data.enquiries.find((e: { code: string }) => e.code === 'EN-QUOTED').myQuote).toMatchObject({
      amount: 12500, etaDays: 4, message: 'With cabling',
    });
    const fixedDoc = await find(s.quoted);
    expect(fixedDoc!.quotes[0]).toEqual(s.rivalQuote);
    expect(fixedDoc!.quotes[1]).toMatchObject({ amount: 12500, etaDays: 4, message: 'With cabling', customerStatus: 'pending' });
    expect(String(fixedDoc!.quotes[1]._id)).toBe(String(both!.quotes[1]._id));

    // No quote yet → nothing to fix.
    await request(app).put(url(s.accepted)).set(auth).send(good).expect(404);

    // The customer (admin) decides → locked.
    await mongoose.connection
      .collection('enquiries')
      .updateOne({ _id: s.open, 'quotes.professional': s.me }, { $set: { 'quotes.$.customerStatus': 'approved', status: 'accepted' } });
    const locked = await request(app).put(url(s.open)).set(auth).send({ amount: 1, etaDays: 1 }).expect(409);
    expect(locked.body.error.message).toContain('already decided');
    expect((await find(s.open))!.quotes[0].amount).toBe(14000);

    // Never sent to the app: other partners' amounts or the admin's flag.
    const text = JSON.stringify(fixed.body);
    expect(text).not.toContain('9999');
    expect(text).not.toContain('flagged');
  });

  it('an offline partner cannot send a quote, and nothing is written', async () => {
    const s = await seed('9710000001', { isAvailable: false });
    const session = await login(app, '+919710000001', 'professional');
    const res = await request(app)
      .post(`/api/v1/professional/enquiries/${s.open}/quote`)
      .set('Authorization', `Bearer ${session.accessToken}`)
      .send({ amount: 14000, etaDays: 3 })
      .expect(403);
    expect(res.body.error.message).toBe('Go online to send quotes.');
    const doc = await find(s.open);
    expect(doc!.quotes).toHaveLength(0);
    expect(doc!.status).toBe('open');
  });
});
