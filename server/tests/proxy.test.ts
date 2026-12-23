import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import type { Express } from 'express';
import { createApp } from '../src/app.js';

let app: Express;

beforeAll(() => {
  app = createApp();
});

// On the VPS every request arrives from Apache (127.0.0.1) with the real client IP in
// X-Forwarded-For. The OTP limit (5 per IP) must count each client separately.
describe('Behind a local reverse proxy (Apache)', () => {
  const send = (ip: string, phone: string) =>
    request(app)
      .post('/api/v1/auth/otp/send')
      .set('X-Forwarded-For', ip)
      .send({ phone, role: 'professional' });

  it('limits OTP requests per real client IP, not for everyone together', async () => {
    for (let i = 0; i < 5; i++) {
      const res = await send('203.0.113.10', `+91987650010${i}`);
      expect(res.status).toBe(200);
    }
    const sixth = await send('203.0.113.10', '+919876500109');
    expect(sixth.status).toBe(429);

    // A different user (different IP behind the same proxy) is not blocked.
    const otherUser = await send('198.51.100.20', '+919876500200');
    expect(otherUser.status).toBe(200);
  });
});
