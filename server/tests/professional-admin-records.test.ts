import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import mongoose from 'mongoose';
import type { Express } from 'express';
import { createApp } from '../src/app.js';
import { Professional } from '../src/modules/professionals/professional.model.js';
import { phoneVariants } from '../src/modules/professionals/professional.service.js';
import { login } from './helpers/login.js';

let app: Express;

beforeAll(async () => {
  app = createApp();
  // Build our indexes first, exactly as the real server does on start-up.
  await Professional.init();
});

// The `professionals` collection is shared with the admin panel, which stores records
// in its own shape: linked by phone, no userId, rating as a plain number.
const adminRecord = (phone: string, name: string) => ({
  name,
  phone,
  email: `${name.toLowerCase()}@example.com`,
  city: 'Pollachi',
  experienceYears: 5,
  skills: ['CCTV installation'],
  status: 'approved',
  isAvailable: true,
  workingDays: ['Mon', 'Tue'],
  workingFrom: '09:00',
  workingTo: '19:00',
  rating: 4.8,
  createdAt: new Date(),
  updatedAt: new Date(),
});

describe('Professionals created in the admin panel', () => {
  it('our indexes never stop the admin adding professionals without userId', async () => {
    const raw = mongoose.connection.collection('professionals');
    // Two records without userId: a plain unique userId index would reject the second.
    await raw.insertOne(adminRecord('9876511111', 'Ravi'));
    await expect(raw.insertOne(adminRecord('9876522222', 'Kumar'))).resolves.toBeDefined();
  });

  it('a professional added by the admin (phone only) is found after app login', async () => {
    const raw = mongoose.connection.collection('professionals');
    // Admin typed the number without +91.
    await raw.insertOne(adminRecord('9876533333', 'Arun'));

    const session = await login(app, '+919876533333', 'professional');
    const me = await request(app)
      .get('/api/v1/professional/me')
      .set('Authorization', `Bearer ${session.accessToken}`)
      .expect(200);

    expect(me.body.data.isRegistered).toBe(true);
    expect(me.body.data.profile.name).toBe('Arun');
    // Returned as stored by the admin panel (not reshaped by our schema).
    expect(me.body.data.profile.rating).toBe(4.8);
    expect(me.body.data.profile.workingFrom).toBe('09:00');
  });
});

describe('phoneVariants', () => {
  it('covers the ways a number may be stored', () => {
    expect(phoneVariants('+919876533333').sort()).toEqual(
      ['+919876533333', '919876533333', '9876533333'].sort(),
    );
  });
});
