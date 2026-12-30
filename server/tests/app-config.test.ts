import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import mongoose from 'mongoose';
import type { Express } from 'express';
import { createApp } from '../src/app.js';

let app: Express;

beforeAll(() => {
  app = createApp();
});

// Shape copied from the real shared DB: { key: 'app', value: { ... }, company }.
describe('GET /public/app-config', () => {
  it('null before the admin panel has app settings', async () => {
    const res = await request(app).get('/api/v1/public/app-config').expect(200);
    expect(res.body.data.app).toBeNull();
    expect(res.body.data.minVersions).toBeDefined(); // kept for older apps
  });

  it('live DB without companies (30 Dec): reads settings.app with no company field', async () => {
    await mongoose.connection.collection('settings').insertOne({ key: 'app', value: { supportPhone: '95978 42418', maintenanceMode: true } });
    const res = await request(app).get('/api/v1/public/app-config').expect(200);
    expect(res.body.data.app).toMatchObject({ maintenanceMode: true, support: { phone: '95978 42418' } });
  });

  it('returns settings.app: versions, forceUpdate, maintenance, support', async () => {
    await mongoose.connection.collection('settings').insertMany([
      { key: 'pricing', value: { commissionPercent: 15 }, company: new mongoose.Types.ObjectId() },
      {
        key: 'app',
        company: new mongoose.Types.ObjectId(),
        value: {
          supportPhone: '95978 42418', supportEmail: 'support@example.com', supportWhatsapp: '', supportHours: '9 AM - 6 PM',
          androidLatest: '1.2.0', androidMin: '1.1.0', iosLatest: '1.0.0', iosMin: '1.0.0', forceUpdate: true, maintenanceMode: false,
        },
      },
    ]);
    const res = await request(app).get('/api/v1/public/app-config').expect(200);
    expect(res.body.data.app).toEqual({
      android: { latest: '1.2.0', min: '1.1.0' },
      ios: { latest: '1.0.0', min: '1.0.0' },
      forceUpdate: true,
      maintenanceMode: false,
      support: { phone: '95978 42418', email: 'support@example.com', whatsapp: null, hours: '9 AM - 6 PM' },
    });
  });
});
