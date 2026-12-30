import { describe, it, expect, beforeAll } from 'vitest';
import request from 'supertest';
import mongoose from 'mongoose';
import type { Express } from 'express';
import { createApp } from '../src/app.js';
import { toPlainText } from '../src/modules/settings/content-pages.service.js';

let app: Express;

beforeAll(() => {
  app = createApp();
});

// Shape copied from the real shared DB: { key, title, <text>, isActive, company }.
describe('GET /public/pages', () => {
  it('lists and opens the app company’s active pages as plain text, before login', async () => {
    const db = mongoose.connection;
    const coreCraft = new mongoose.Types.ObjectId();
    const other = new mongoose.Types.ObjectId();
    await db.collection('companies').insertMany([
      { _id: coreCraft, name: 'CoreCraft', isActive: true },
      { _id: other, name: 'neuralarc', isActive: true },
    ]);
    await db.collection('settings').insertOne({ key: 'app', value: {}, company: coreCraft });
    await db.collection('contentpages').insertMany([
      { key: 'terms', title: 'Terms & Conditions', body: '<p>Be on time.</p><p>Be kind&nbsp;&amp; safe.</p>', isActive: true, company: coreCraft },
      { key: 'privacy', title: 'Privacy Policy', content: 'We keep your phone number safe.', isActive: true, company: coreCraft },
      { key: 'old_page', title: 'Old', body: 'x', isActive: false, company: coreCraft },
      { key: 'terms', title: 'Other company terms', body: 'Not ours', isActive: true, company: other },
    ]);

    const list = await request(app).get('/api/v1/public/pages').expect(200);
    expect(list.body.data.pages).toEqual([
      { key: 'terms', title: 'Terms & Conditions' },
      { key: 'privacy', title: 'Privacy Policy' },
    ]);

    const terms = await request(app).get('/api/v1/public/pages/terms').expect(200);
    expect(terms.body.data).toMatchObject({ key: 'terms', title: 'Terms & Conditions', text: 'Be on time.\n\nBe kind & safe.' });
    const privacy = await request(app).get('/api/v1/public/pages/privacy').expect(200);
    expect(privacy.body.data.text).toBe('We keep your phone number safe.');

    await request(app).get('/api/v1/public/pages/old_page').expect(404); // switched off
    await request(app).get('/api/v1/public/pages/nope').expect(404);
    await request(app).get('/api/v1/public/pages/%24where').expect(404);
  });

  it('live DB without companies (30 Dec): pages have no company field and still open', async () => {
    const db = mongoose.connection;
    await db.collection('companies_old').insertOne({ name: 'CoreCraft', isActive: true });
    await db.collection('settings').insertOne({ key: 'app', value: {} });
    await db.collection('contentpages').insertMany([
      { key: 'terms', title: 'Terms & Conditions', body: '<p>Be on time.</p>', isActive: true },
      { key: 'old_page', title: 'Old', body: 'x', isActive: false },
    ]);
    const list = await request(app).get('/api/v1/public/pages').expect(200);
    expect(list.body.data.pages).toEqual([{ key: 'terms', title: 'Terms & Conditions' }]);
    const terms = await request(app).get('/api/v1/public/pages/terms').expect(200);
    expect(terms.body.data.text).toBe('Be on time.');
    await request(app).get('/api/v1/public/pages/old_page').expect(404);
  });

  it('turns editor HTML into plain text', () => {
    expect(toPlainText('<h2>Fees</h2><ul><li>15%</li><li>GST</li></ul>Line<br/>two')).toBe('Fees\n\n• 15%\n\n• GST\n\nLine\ntwo');
  });
});
