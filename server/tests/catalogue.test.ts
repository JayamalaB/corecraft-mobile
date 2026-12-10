import { describe, it, expect, beforeAll, beforeEach } from 'vitest';
import request from 'supertest';
import { createApp } from '../src/app.js';
import { Category } from '../src/modules/catalogue/category.model.js';
import { Service } from '../src/modules/catalogue/service.model.js';
import type { Express } from 'express';

let app: Express;

beforeAll(() => {
  process.env.JWT_ACCESS_SECRET = 'test_access_secret_at_least_32_characters_long';
  process.env.JWT_REFRESH_SECRET = 'test_refresh_secret_at_least_32_characters_long';
  process.env.MONGO_URI = 'mongodb://localhost:27017/test';
  process.env.REDIS_URL = 'redis://localhost:6379';
  app = createApp();
});

beforeEach(async () => {
  const cat = await Category.create({
    name: 'Plumbing',
    slug: 'plumbing',
    icon: '🔧',
    active: true,
    order: 1,
  });
  await Service.create({
    categoryId: cat._id,
    name: 'Pipe Repair',
    description: 'Fix leaking pipes',
    bookingMode: 'ADMIN_QUOTE',
    active: true,
  });
});

describe('GET /api/v1/public/catalogue', () => {
  it('returns active categories with their services', async () => {
    const res = await request(app).get('/api/v1/public/catalogue');
    expect(res.status).toBe(200);
    expect(Array.isArray(res.body.data)).toBe(true);
    expect(res.body.data.length).toBeGreaterThan(0);
    const item = res.body.data[0] as { category: { slug: string }; services: unknown[] };
    expect(item.category.slug).toBe('plumbing');
    expect(Array.isArray(item.services)).toBe(true);
  });
});
