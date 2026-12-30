import mongoose from 'mongoose';
import { AppError } from '../../shared/errors/AppError.js';
import { appCompanyId } from './app-settings.service.js';

// The admin panel's `contentpages` (Terms, Privacy, Cancellation, Refund): { key, title,
// <text>, isActive, company }. Read only. The apps show them before login too (the Play Store
// asks for a privacy policy that can be opened at any time), so the company is the apps' one.

/** Which pages exist, e.g. [{ key: 'terms', title: 'Terms & Conditions' }]. */
export async function listContentPages(): Promise<{ key: string; title: string }[]> {
  const company = await appCompanyId();
  if (!company) return [];
  const pages = await mongoose.connection
    .collection('contentpages')
    .find({ company, isActive: { $ne: false } }, { projection: { key: 1, title: 1 } })
    .toArray();
  return pages
    .filter((p) => typeof p.key === 'string' && p.key)
    .map((p) => ({ key: p.key as string, title: typeof p.title === 'string' && p.title.trim() ? p.title.trim() : (p.key as string) }));
}

/**
 * Rich text from the admin panel's editor → plain text with paragraphs, so the app never
 * runs HTML. "<p>Hello&nbsp;<b>you</b></p><p>Bye</p>" → "Hello you\n\nBye".
 */
export function toPlainText(value: string): string {
  return value
    .replace(/<\s*br\s*\/?>/gi, '\n')
    .replace(/<\s*\/\s*(p|div|h[1-6]|li|ul|ol)\s*>/gi, '\n\n')
    .replace(/<\s*li[^>]*>/gi, '• ')
    .replace(/<[^>]*>/g, '')
    .replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/[ \t]+\n/g, '\n')
    .replace(/\n{3,}/g, '\n\n')
    .trim();
}

/** One page as plain text. The text field's name is not in the guide, so the usual ones are tried. */
export async function getContentPage(key: string): Promise<{ key: string; title: string; text: string; updatedAt: unknown }> {
  const company = await appCompanyId();
  const page = company
    ? await mongoose.connection.collection('contentpages').findOne({ company, key, isActive: { $ne: false } })
    : null;
  if (!page) throw AppError.notFound('Page');
  const raw = [page.body, page.content, page.html, page.text, page.description].find((v) => typeof v === 'string' && v.trim());
  return {
    key,
    title: typeof page.title === 'string' && page.title.trim() ? page.title.trim() : key,
    text: typeof raw === 'string' ? toPlainText(raw) : '',
    updatedAt: page.updatedAt ?? null,
  };
}
