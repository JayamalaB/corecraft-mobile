import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import type { Express } from 'express';
import { createApp } from '../src/app.js';
import { login } from './helpers/login.js';

let app: Express;

beforeAll(() => {
  app = createApp();
});

const phone = '+919876500002';

describe('Professional — login and /professional/me', () => {
  it('one phone can be a customer and a professional; /me tells if registered', async () => {
    const asCustomer = await login(app, phone, 'customer');
    const asProfessional = await login(app, phone, 'professional');

    // Two separate accounts, both brand new.
    expect(asCustomer.isNewUser).toBe(true);
    expect(asProfessional.isNewUser).toBe(true);
    expect(asProfessional.userId).not.toBe(asCustomer.userId);

    // A new professional has no profile yet → the app should open Registration.
    const me = await request(app)
      .get('/api/v1/professional/me')
      .set('Authorization', `Bearer ${asProfessional.accessToken}`)
      .expect(200);
    expect(me.body.data).toEqual({ profile: null, isRegistered: false });

    // A customer token is not allowed on professional routes.
    await request(app)
      .get('/api/v1/professional/me')
      .set('Authorization', `Bearer ${asCustomer.accessToken}`)
      .expect(403);
  });
});
