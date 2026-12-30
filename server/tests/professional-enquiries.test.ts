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

/** Two companies, CCTV + Network services, and enquiries that do / don't match Murugan. */
async function seed(phone: string, proExtra: Record<string, unknown>) {
  const db = mongoose.connection;
  const company = id();
  const otherCompany = id();
  const me = id();
  const rival = id();
  const cctv = id(); // category
  const network = id(); // category
  const cctvService = id();
  const networkService = id();
  await db.collection('professionals').insertOne({
    _id: me, name: 'Murugan S', phone, company, status: 'active', isAvailable: true, city: 'Pollachi', skills: [cctv], ...proExtra,
  });
  await db.collection('services').insertMany([
    { _id: cctvService, name: 'Multi-camera Site Project', category: cctv, company, bookingType: 'enquiry' },
    { _id: networkService, name: 'Office Network Cabling', category: network, company, bookingType: 'enquiry' },
  ]);
  const customer = id();
  const quote = (professional: mongoose.Types.ObjectId, extra: object = {}) => ({
    _id: id(), professional, amount: 14000, message: 'Includes material', etaDays: 3, customerStatus: 'pending', flagged: false,
    createdAt: new Date(), ...extra,
  });
  const enquiry = (code: string, extra: object) => ({
    code, customer, service: cctvService, title: code, description: 'details', city: 'Pollachi', media: [], status: 'open',
    quotes: [], company, createdAt: new Date(), ...extra,
  });
  await db.collection('enquiries').insertMany([
    enquiry('EN-A', { createdAt: new Date('2026-12-08') }), // matches
    enquiry('EN-B', { status: 'quoted', city: 'pollachi', quotes: [quote(rival, { amount: 9999 })], createdAt: new Date('2026-12-07') }), // matches
    enquiry('EN-C', { service: networkService }), // other skill
    enquiry('EN-D', { city: 'Coimbatore', createdAt: new Date('2026-12-09') }), // other city: matches (skill only, 30 Dec)
    enquiry('EN-H', { city: null, createdAt: new Date('2026-12-10') }), // no city ("None" in the admin form): matches
    enquiry('EN-E', { status: 'accepted' }), // no longer takes quotes
    enquiry('EN-F', {
      status: 'closed', city: 'Coimbatore', service: networkService, createdAt: new Date('2026-12-01'),
      quotes: [quote(me, { amount: 17500, etaDays: 4, customerStatus: 'approved', flagged: true })],
    }), // already quoted by me
    enquiry('EN-G', { company: otherCompany }), // another company
  ]);
}

describe('GET /professional/enquiries', () => {
  it('matches by skill/category + open/quoted (any city), plus my own quotes; hides private data', async () => {
    await seed('9710000000', {});
    const session = await login(app, '+919710000000', 'professional');
    const res = await request(app).get('/api/v1/professional/enquiries').set('Authorization', `Bearer ${session.accessToken}`).expect(200);

    const { enquiries, canQuote } = res.body.data;
    expect(canQuote).toBe(true);
    // Newest first. Not: EN-C (other skill), EN-E (accepted), EN-G (other company).
    expect(enquiries.map((e: { code: string }) => e.code)).toEqual(['EN-H', 'EN-D', 'EN-A', 'EN-B', 'EN-F']);
    const byCode = (code: string) => enquiries.find((e: { code: string }) => e.code === code);
    expect(byCode('EN-H')).toMatchObject({ city: null, status: 'open' });
    expect(byCode('EN-A')).toMatchObject({ service: 'Multi-camera Site Project', status: 'open', quoteCount: 0, myQuote: null });
    expect(byCode('EN-B')).toMatchObject({ quoteCount: 1, myQuote: null });
    expect(byCode('EN-F').myQuote).toEqual(
      expect.objectContaining({ amount: 17500, etaDays: 4, customerStatus: 'approved', message: 'Includes material' }),
    );
    // Never sent: the customer, other professionals' quotes, the admin's flag.
    const text = JSON.stringify(res.body);
    expect(text).not.toContain('customer"');
    expect(text).not.toContain('9999');
    expect(text).not.toContain('flagged');
  });

  it('an offline partner sees only enquiries they already quoted on', async () => {
    await seed('9710000001', { isAvailable: false });
    const session = await login(app, '+919710000001', 'professional');
    const res = await request(app).get('/api/v1/professional/enquiries').set('Authorization', `Bearer ${session.accessToken}`).expect(200);
    expect(res.body.data.canQuote).toBe(false);
    expect(res.body.data.enquiries.map((e: { code: string }) => e.code)).toEqual(['EN-F']);
  });
});
