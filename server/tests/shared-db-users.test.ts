import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import mongoose from 'mongoose';
import type { Express } from 'express';
import { createApp } from '../src/app.js';
import { smsProvider } from '../src/shared/providers/sms.provider.js';
import { vi } from 'vitest';
import { login } from './helpers/login.js';

let app: Express;

beforeAll(async () => {
  app = createApp();
  // Recreate the shared VPS database's rule: each phone number only once in users.
  const users = mongoose.connection.collection('users');
  await users.createIndex({ phone: 1 }, { unique: true });
});

describe('Shared database: users.phone is unique', () => {
  it('a number already used for another role gets a clear 409, not a server error', async () => {
    const phone = '+919876544444';
    await login(app, phone, 'customer');

    // Same number, professional role: send + verify the OTP by hand to see the error.
    let otp = '';
    const spy = vi.spyOn(smsProvider, 'sendOtp').mockImplementation(async (_p, code) => {
      otp = code;
    });
    await request(app).post('/api/v1/auth/otp/send').send({ phone, role: 'professional' }).expect(200);
    spy.mockRestore();

    const res = await request(app)
      .post('/api/v1/auth/otp/verify')
      .send({ phone, role: 'professional', otp });

    expect(res.status).toBe(409);
    expect(res.body.error.message).toContain('already registered as a customer');
  });
});
