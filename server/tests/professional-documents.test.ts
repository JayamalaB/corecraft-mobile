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

const { ObjectId } = mongoose.Types;

// Smallest real file starts (the server checks the first bytes, not the name).
const jpeg = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), Buffer.alloc(200, 7)]);
const pdf = Buffer.from('%PDF-1.4\n% test document\n');

describe('Partner documents: add and upload a file (file on our server, full link in fileUrl)', () => {
  it('uploads a photo: full link saved, status back to pending, nothing else changed, file opens', async () => {
    const db = mongoose.connection;
    const company = new ObjectId();
    const aadhaarId = new ObjectId();
    const admin = new ObjectId();
    const reviewedAt = new Date('2026-12-30T09:46:00Z');
    const original = {
      name: 'Murugan S', phone: '9710000000', company, status: 'active',
      documents: [
        // As the admin panel leaves a rejected document (30 Dec): reason + who/when.
        { docType: 'aadhaar', number: '123456789012', status: 'rejected', _id: aadhaarId, reviewedAt, reviewedBy: admin, rejectReason: 'not valid' },
        { docType: 'address_proof', number: 'AP-207', status: 'approved', _id: new ObjectId() },
      ],
      rating: { avg: 4.5, count: 2 },
      updatedAt: new Date('2026-12-01'),
    };
    const { insertedId } = await db.collection('professionals').insertOne({ ...original });
    const session = await login(app, '+919710000000', 'professional');
    const auth = { Authorization: `Bearer ${session.accessToken}` };
    const upload = (docType: string, body: Buffer, type = 'image/jpeg') =>
      request(app).post(`/api/v1/professional/documents/${docType}/file`).set(auth).set('Content-Type', type).send(body);

    // The app sees why it was rejected, but never the admin's id.
    const me = await request(app).get('/api/v1/professional/me').set(auth).expect(200);
    const shown = me.body.data.profile.documents[0];
    expect(shown).toMatchObject({ docType: 'aadhaar', status: 'rejected', rejectReason: 'not valid', number: '••••9012' });
    expect(shown).not.toHaveProperty('reviewedBy');

    // Not a real image (text pretending to be a JPG) → refused, nothing saved.
    await upload('aadhaar', Buffer.from('hello, not an image')).expect(400);
    // No such document on this partner → 404.
    await upload('pan', jpeg).expect(404);
    // Over 5 MB → 413 with a simple message.
    const big = await upload('aadhaar', Buffer.concat([jpeg, Buffer.alloc(5 * 1024 * 1024)])).expect(413);
    expect(big.body.error.message).toMatch(/5 MB/);
    let stored = await db.collection('professionals').findOne({ _id: insertedId });
    expect(stored!.documents[0].fileUrl).toBeUndefined();

    const res = await upload('aadhaar', jpeg).expect(200);
    const link: string = res.body.data.fileUrl;
    // A FULL link (the admin panel opens it as it is), with a long random name.
    expect(link).toMatch(/^https?:\/\/[^/]+\/server\/uploads\/kyc\/[a-f0-9]{48}\.jpg$/);
    expect(res.body.data).toMatchObject({ docType: 'aadhaar', status: 'pending', number: '••••9012' });

    stored = await db.collection('professionals').findOne({ _id: insertedId });
    // New photo → pending again, the old reason is cleared, the admin's review history stays.
    expect(stored!.documents[0]).toEqual({
      docType: 'aadhaar', number: '123456789012', status: 'pending', _id: aadhaarId, fileUrl: link, reviewedAt, reviewedBy: admin,
    });
    // Only that document's fileUrl/status and the record's updatedAt changed.
    expect(stored!.documents[1]).toEqual(original.documents[1]);
    const { documents: _d, updatedAt, _id, ...rest } = stored!;
    const { documents: _d0, updatedAt: _u0, ...restBefore } = original;
    expect(rest).toEqual(restBefore);
    expect(updatedAt.getTime()).toBeGreaterThan(original.updatedAt.getTime());

    // The link opens the same file, with the right type and allowed on the admin panel's pages.
    const path = new URL(link).pathname;
    const file = await request(app).get(path).buffer(true).parse((r, cb) => {
      const chunks: Buffer[] = [];
      r.on('data', (c: Buffer) => chunks.push(c));
      r.on('end', () => cb(null, Buffer.concat(chunks)));
    }).expect(200);
    expect(file.headers['content-type']).toBe('image/jpeg');
    expect(file.headers['cross-origin-resource-policy']).toBe('cross-origin');
    expect(Buffer.compare(file.body as Buffer, jpeg)).toBe(0);
    // Links saved before 30 Dec (/api/v1/files/kyc/…) still open the same file.
    await request(app).get(path.replace('/server/uploads/', '/api/v1/files/')).expect(200);

    // A PDF works too; replacing keeps the old file but the document points to the new one.
    const second = await upload('aadhaar', pdf, 'application/pdf').expect(200);
    expect(second.body.data.fileUrl).toMatch(/\.pdf$/);
    expect(second.body.data.fileUrl).not.toBe(link);

    // Only names we created are served; no folder listing, no other folders, no tricks.
    await request(app).get('/server/uploads/kyc/').expect(404);
    await request(app).get('/server/uploads/kyc/..%2F..%2F.env').expect(404);
    await request(app).get('/server/uploads/../.env').expect(404);
    await request(app).get('/server/.env').expect(404);
    await request(app).get('/api/v1/files/kyc/').expect(404);
    await request(app).get('/api/v1/files/kyc/abc123.jpg').expect(404);
    await request(app).get(`/api/v1/files/other/${path.split('/').pop()}`).expect(404);
    await request(app).get('/api/v1/files/kyc/..%2F..%2F.env').expect(404);
    await request(app).get(`/api/v1/files/kyc/${'0'.repeat(48)}.jpg`).expect(404);
  });

  it('adds a new document (pending, one of each type); other partners and companies untouched', async () => {
    const db = mongoose.connection;
    const company = new ObjectId();
    const { insertedId } = await db.collection('professionals').insertOne({
      name: 'Hari Prasad', phone: '9710001688', company, status: 'pending', documents: [],
    });
    const otherDoc = { docType: 'pan', number: 'ABCDE1234F', status: 'approved', _id: new ObjectId() };
    const other = await db.collection('professionals').insertOne({
      name: 'Other partner', phone: '9710009999', company, status: 'active', documents: [otherDoc],
    });
    const session = await login(app, '+919710001688', 'professional');
    const auth = { Authorization: `Bearer ${session.accessToken}` };
    const add = (body: object) => request(app).post('/api/v1/professional/documents').set(auth).send(body);

    await add({ docType: 'pan', number: 'x' }).expect(400); // too short
    await add({ docType: 'photo', number: 'ABCDE1234F' }).expect(400); // not an allowed type
    await add({ docType: 'pan', number: 'ABCDE1234F', status: 'approved' }).expect(400); // can't set status

    const res = await add({ docType: 'pan', number: ' ABCDE1234F ' }).expect(201);
    expect(res.body.data).toEqual({ docType: 'pan', number: '••••234F', status: 'pending' });
    await add({ docType: 'pan', number: 'ABCDE9999Z' }).expect(409); // one of each type

    const mine = await db.collection('professionals').findOne({ _id: insertedId });
    expect(mine!.documents).toHaveLength(1);
    expect(mine!.documents[0]).toMatchObject({ docType: 'pan', number: 'ABCDE1234F', status: 'pending' });
    expect(mine!.documents[0]._id).toBeInstanceOf(ObjectId);
    expect(mine!.status).toBe('pending'); // the partner's own status never changes here

    // Upload a file to the new document; the other partner's PAN stays exactly as it was.
    await request(app)
      .post('/api/v1/professional/documents/pan/file')
      .set(auth)
      .set('Content-Type', 'image/png')
      .send(Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), Buffer.alloc(64)]))
      .expect(200);
    expect((await db.collection('professionals').findOne({ _id: other.insertedId }))!.documents).toEqual([otherDoc]);
    // Not logged in → refused.
    await request(app).post('/api/v1/professional/documents').send({ docType: 'pan', number: 'ABCDE1234F' }).expect(401);
  });
});
