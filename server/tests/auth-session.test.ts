import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import type { Express } from 'express';
import { createApp } from '../src/app.js';
import { login } from './helpers/login.js';

let app: Express;

beforeAll(() => {
  app = createApp();
});

const phone = '+919876500001';

describe('Auth — session (me, refresh, logout)', () => {
  it('GET /auth/me rejects a request without a token', async () => {
    const res = await request(app).get('/api/v1/auth/me');
    expect(res.status).toBe(401);
  });

  it('me works, refresh rotates tokens, and logout only ends one device', async () => {
    // Two devices log in to the same account.
    const deviceA = await login(app, phone, 'customer');
    const deviceB = await login(app, phone, 'customer');
    expect(deviceA.userId).toBe(deviceB.userId);

    // GET /auth/me returns the logged-in user.
    const me = await request(app)
      .get('/api/v1/auth/me')
      .set('Authorization', `Bearer ${deviceA.accessToken}`)
      .expect(200);
    expect(me.body.data.user).toMatchObject({ phone, role: 'customer', status: 'active' });

    // Refresh gives device A a new refresh token...
    const refreshed = await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: deviceA.refreshToken })
      .expect(200);
    const newRefreshA: string = refreshed.body.data.refreshToken;
    expect(newRefreshA).not.toBe(deviceA.refreshToken);

    // ...and the old one must stop working.
    await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: deviceA.refreshToken })
      .expect(401);

    // Device A logs out.
    await request(app)
      .post('/api/v1/auth/logout')
      .set('Authorization', `Bearer ${deviceA.accessToken}`)
      .send({ refreshToken: newRefreshA })
      .expect(200);

    // Device A's token no longer works, but device B is still logged in.
    await request(app).post('/api/v1/auth/refresh').send({ refreshToken: newRefreshA }).expect(401);
    await request(app)
      .post('/api/v1/auth/refresh')
      .send({ refreshToken: deviceB.refreshToken })
      .expect(200);
  });
});
