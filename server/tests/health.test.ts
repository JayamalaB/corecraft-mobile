import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import { createApp } from '../src/app.js';
import type { Express } from 'express';

let app: Express;

beforeAll(() => {
  // env is loaded via dotenv or test environment
  process.env.JWT_ACCESS_SECRET = 'test_access_secret_at_least_32_characters_long';
  process.env.JWT_REFRESH_SECRET = 'test_refresh_secret_at_least_32_characters_long';
  process.env.MONGO_URI = 'mongodb://localhost:27017/test';
  process.env.REDIS_URL = 'redis://localhost:6379';
  app = createApp();
});

describe('GET /api/v1/public/health', () => {
  it('returns 200 with status ok', async () => {
    const res = await request(app).get('/api/v1/public/health');
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('ok');
    expect(['connected', 'disconnected']).toContain(res.body.db);
    expect(res.body.timestamp).toBeDefined();
    expect(res.body.uptime).toBeGreaterThanOrEqual(0);
  });
});

describe('GET /api/v1/public/app-config', () => {
  it('returns minimum version config', async () => {
    const res = await request(app).get('/api/v1/public/app-config');
    expect(res.status).toBe(200);
    expect(res.body.data.minVersions.customer).toBeDefined();
    expect(res.body.data.minVersions.professional).toBeDefined();
  });
});

describe('Unknown route', () => {
  it('returns 404 for unknown path', async () => {
    const res = await request(app).get('/api/v1/unknown-path-xyz');
    expect(res.status).toBe(404);
  });
});
