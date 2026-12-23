import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import { createApp } from '../src/app.js';
import type { Express } from 'express';

// uses mongodb-memory-server via tests/setup.ts
let app: Express;

beforeAll(() => {
  process.env.JWT_ACCESS_SECRET = 'test_access_secret_at_least_32_characters_long';
  process.env.JWT_REFRESH_SECRET = 'test_refresh_secret_at_least_32_characters_long';
  process.env.MONGO_URI = 'mongodb://localhost:27017/test'; // overridden by setup.ts memory server
  process.env.REDIS_URL = 'redis://localhost:6379';
  app = createApp();
});

const phone = '+919876543210';
const role = 'customer';

describe('Auth — OTP flow', () => {
  it('POST /auth/otp/send rejects invalid phone', async () => {
    const res = await request(app)
      .post('/api/v1/auth/otp/send')
      .send({ phone: '12345', role });
    expect(res.status).toBe(400);
    expect(res.body.error.code).toBe('VALIDATION_ERROR');
  });

  it('POST /auth/otp/send accepts valid phone and returns 200', async () => {
    const res = await request(app)
      .post('/api/v1/auth/otp/send')
      .send({ phone, role });
    expect(res.status).toBe(200);
    expect(res.body.message).toBe('OTP sent');
    // DEV_OTP_MODE is off here (as in production), so the code must not be in the reply.
    expect(res.body.devOtp).toBeUndefined();
  });

  it('POST /auth/otp/verify rejects wrong OTP', async () => {
    // Send OTP first
    await request(app).post('/api/v1/auth/otp/send').send({ phone, role });

    const res = await request(app)
      .post('/api/v1/auth/otp/verify')
      .send({ phone, otp: '000000', role });
    expect(res.status).toBe(401);
    expect(res.body.error.code).toBe('INVALID_OTP');
  });

  it('POST /auth/otp/verify rejects if no OTP was sent', async () => {
    const res = await request(app)
      .post('/api/v1/auth/otp/verify')
      .send({ phone: '+919000000001', otp: '123456', role });
    expect(res.status).toBe(401);
  });

  it('POST /auth/refresh rejects garbage token', async () => {
    const res = await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: 'not.a.real.token' });
    expect(res.status).toBe(401);
  });
});
