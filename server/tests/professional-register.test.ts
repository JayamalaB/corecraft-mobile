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

// (slug only because our old test Category model adds a unique slug index; the real DB is untouched.)
const { ObjectId } = mongoose.Types;

/** Two companies like the real DB (CoreCraft and neuralarc); the app's one has settings.app. */
async function seed() {
  const db = mongoose.connection;
  const coreCraft = new ObjectId();
  const other = new ObjectId();
  await db.collection('companies').insertMany([
    { _id: coreCraft, name: 'CoreCraft', isActive: true },
    { _id: other, name: 'neuralarc', isActive: true },
  ]);
  await db.collection('settings').insertOne({ key: 'app', value: { supportPhone: '95978 42418' }, company: coreCraft });
  const cctv = new ObjectId();
  const plumbing = new ObjectId();
  const switchedOff = new ObjectId();
  const otherCompanySkill = new ObjectId();
  await db.collection('categories').insertMany([
    { _id: plumbing, name: 'Plumbing', slug: 'plumbing', isActive: true, company: coreCraft },
    { _id: cctv, name: 'CCTV', slug: 'cctv', isActive: true, company: coreCraft },
    { _id: switchedOff, name: 'Old category', slug: 'old', isActive: false, company: coreCraft },
    { _id: otherCompanySkill, name: 'Other company skill', slug: 'other', isActive: true, company: other },
  ]);
  await db.collection('serviceareas').insertMany([
    { city: 'Tiruppur', state: 'Tamil Nadu', zones: [], isActive: true, company: coreCraft },
    { city: 'Coimbatore', state: 'Tamil Nadu', zones: [], isActive: true, company: coreCraft },
    { city: 'Salem', state: 'Tamil Nadu', zones: [], isActive: false, company: coreCraft },
    { city: 'Chennai', state: 'Tamil Nadu', zones: [], isActive: true, company: other },
  ]);
  return { coreCraft, other, cctv, plumbing, switchedOff, otherCompanySkill };
}

const goodForm = (skills: string[]) => ({
  name: '  Ravi Kumar ',
  email: 'Ravi@Example.com',
  city: 'coimbatore',
  experienceYears: 6,
  skills,
  bio: 'CCTV and plumbing work for homes and shops.',
  workingDays: ['Sat', 'Mon', 'Tue'],
  workingFrom: '09:00',
  workingTo: '18:00',
  documents: [
    { docType: 'aadhaar', number: '1234 5678 9012' },
    { docType: 'address_proof', number: 'AP-207' },
  ],
});

describe('Joining CoreCraft from the app', () => {
  it('offers the company lists and creates a pending record in the admin panel shape', async () => {
    const ids = await seed();
    const session = await login(app, '+919710005001', 'professional');
    const auth = { Authorization: `Bearer ${session.accessToken}` };

    // Before joining: no partner record.
    const before = await request(app).get('/api/v1/professional/me').set(auth).expect(200);
    expect(before.body.data.isRegistered).toBe(false);

    // Options: only this company's active categories and cities.
    const options = await request(app).get('/api/v1/professional/join-options').set(auth).expect(200);
    expect(options.body.data.skills).toEqual([
      { id: String(ids.cctv), name: 'CCTV' },
      { id: String(ids.plumbing), name: 'Plumbing' },
    ]);
    expect(options.body.data.cities).toEqual(['Coimbatore', 'Tiruppur']);
    expect(options.body.data.documentTypes).toContainEqual({ type: 'id_proof', label: 'Other ID proof' });

    const post = (body: object) => request(app).post('/api/v1/professional/register').set(auth).send(body);
    const good = goodForm([String(ids.cctv), String(ids.plumbing)]);

    // Refused: the app can never set status, rating, company or the phone.
    await post({ ...good, status: 'active' }).expect(400);
    await post({ ...good, phone: '9000000000' }).expect(400);
    await post({ ...good, company: String(ids.other) }).expect(400);
    // Refused: lists and values that don't match the company's data.
    await post({ ...good, skills: [String(ids.otherCompanySkill)] }).expect(400);
    await post({ ...good, skills: [String(ids.switchedOff)] }).expect(400);
    await post({ ...good, skills: [] }).expect(400);
    await post({ ...good, city: 'Chennai' }).expect(400); // other company's city
    await post({ ...good, city: 'Salem' }).expect(400); // switched off
    await post({ ...good, documents: [] }).expect(400);
    await post({ ...good, documents: [{ docType: 'photo', number: 'x123' }] }).expect(400);
    await post({ ...good, documents: [good.documents[0], good.documents[0]] }).expect(400);
    await post({ ...good, workingFrom: '18:00', workingTo: '09:00' }).expect(400);
    await post({ ...good, email: 'not-an-email' }).expect(400);
    expect(await mongoose.connection.collection('professionals').countDocuments()).toBe(0);

    const res = await post(good).expect(201);
    expect(res.body.data.isRegistered).toBe(true);
    expect(res.body.data.profile).toMatchObject({ status: 'pending', skillNames: ['CCTV', 'Plumbing'] });

    // Exactly the fields and types of a real pending record from the admin panel.
    const saved = await mongoose.connection.collection('professionals').findOne({ phone: '9710005001' });
    expect(saved).toEqual({
      _id: expect.any(ObjectId),
      name: 'Ravi Kumar',
      phone: '9710005001',
      email: 'ravi@example.com',
      city: 'Coimbatore',
      experienceYears: 6,
      bio: 'CCTV and plumbing work for homes and shops.',
      skills: [ids.cctv, ids.plumbing],
      documents: [
        { docType: 'aadhaar', number: '1234 5678 9012', status: 'pending', _id: expect.any(ObjectId) },
        { docType: 'address_proof', number: 'AP-207', status: 'pending', _id: expect.any(ObjectId) },
      ],
      status: 'pending',
      isAvailable: false,
      workingDays: ['Mon', 'Tue', 'Sat'],
      workingFrom: '09:00',
      workingTo: '18:00',
      rating: { avg: 0, count: 0 },
      createdAt: expect.any(Date),
      updatedAt: expect.any(Date),
      __v: 0,
      company: ids.coreCraft,
    });

    // Now the app sees the pending record (the "under review" screen).
    const after = await request(app).get('/api/v1/professional/me').set(auth).expect(200);
    expect(after.body.data).toMatchObject({ isRegistered: true, profile: { status: 'pending' } });

    // Joining twice is refused, and nothing is added.
    await post(good).expect(409);
    expect(await mongoose.connection.collection('professionals').countDocuments()).toBe(1);
  });

  it('live DB without companies (30 Dec): lists everything active and saves no company field', async () => {
    const db = mongoose.connection;
    const session = await login(app, '+919710005002', 'professional');
    const auth = { Authorization: `Bearer ${session.accessToken}` };

    // Empty database: the form simply has nothing to pick yet (no longer "closed").
    const empty = await request(app).get('/api/v1/professional/join-options').set(auth).expect(200);
    expect(empty.body.data).toMatchObject({ skills: [], cities: [] });

    // The live shape: companies renamed to companies_old, no record has `company`.
    await db.collection('companies_old').insertOne({ name: 'CoreCraft', isActive: true });
    await db.collection('settings').insertOne({ key: 'app', value: { supportPhone: '95978 42418' } });
    const cctv = new ObjectId();
    await db.collection('categories').insertMany([
      { _id: cctv, name: 'CCTV', slug: 'cctv-live', isActive: true },
      { name: 'Old category', slug: 'old-live', isActive: false },
    ]);
    await db.collection('serviceareas').insertMany([
      { city: 'Pollachi', state: 'Tamil Nadu', zones: [], isActive: true },
      { city: 'Salem', state: 'Tamil Nadu', zones: [], isActive: false },
    ]);

    const options = await request(app).get('/api/v1/professional/join-options').set(auth).expect(200);
    expect(options.body.data.skills).toEqual([{ id: String(cctv), name: 'CCTV' }]);
    expect(options.body.data.cities).toEqual(['Pollachi']);

    const form = { ...goodForm([String(cctv)]), city: 'Pollachi' };
    await request(app).post('/api/v1/professional/register').set(auth).send(form).expect(201);
    const saved = await db.collection('professionals').findOne({ phone: '9710005002' });
    expect(saved).toMatchObject({ name: 'Ravi Kumar', city: 'Pollachi', status: 'pending', skills: [cctv] });
    expect(saved).not.toHaveProperty('company'); // like the admin panel's records now

    // The same number cannot join twice.
    const again = await request(app).post('/api/v1/professional/register').set(auth).send(form).expect(409);
    expect(again.body.error?.message ?? again.body.message).toMatch(/already has a CoreCraft partner account/);
    expect(await db.collection('professionals').countDocuments()).toBe(1);
  });
});
