import { randomBytes } from 'node:crypto';
import { mkdir, writeFile } from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import type { Request } from 'express';
import { env } from '../../config/env.js';
import { AppError } from '../../shared/errors/AppError.js';

// Partners' files (decided 30 Dec): our server keeps the file in the project's
// server/uploads/<folder>/ and the shared DB gets only the FULL link in the existing
// `fileUrl` field, e.g.
//   https://chat.neuralarc.com/server/uploads/kyc/<48 random hex>.jpg
// (format chosen by the user). Links made before this change (/api/v1/files/kyc/…) still open.
// A full link (not a path) so the admin panel can open it as it is.
// KYC files are private: the name is long and random (cannot be guessed), and the folder
// is never listed.

/** Same limit as the admin panel's form: "JPG, PNG or PDF up to 5 MB each". */
export const MAX_FILE_BYTES = 5 * 1024 * 1024;

/** Allowed file types → file name ending. */
export const FILE_TYPES = {
  'image/jpeg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
  'application/pdf': 'pdf',
} as const;
type FileType = keyof typeof FILE_TYPES;
type Ending = (typeof FILE_TYPES)[FileType];

/** Folders inside FILES_DIR: kyc = ID documents (job photos later). */
export const FILE_FOLDERS = ['kyc'] as const;
export type FileFolder = (typeof FILE_FOLDERS)[number];

/** File name we create: 48 hex characters + ending. Anything else is never served. */
export const STORED_NAME = /^[a-f0-9]{48}\.(jpg|png|webp|pdf)$/;

const CONTENT_TYPE_BY_ENDING: Record<Ending, FileType> = {
  jpg: 'image/jpeg',
  png: 'image/png',
  webp: 'image/webp',
  pdf: 'application/pdf',
};

/**
 * The folder for files, or null when uploads are off. The live server needs FILES_DIR in
 * .env (outside dist/); development and tests use a temporary folder.
 */
export function filesDir(): string {
  if (env.FILES_DIR.trim()) return path.resolve(env.FILES_DIR.trim());
  if (env.NODE_ENV === 'test') return path.join(os.tmpdir(), 'corecraft-files');
  // The server's own folder (on the VPS: public_html/chat.neuralarc.com/server/uploads).
  // Deploys only swap dist/, so files here are kept; git ignores this folder.
  return path.resolve('uploads');
}

/** Address path the files are opened at (the user's chosen link format). */
export const FILES_URL_PATH = '/server/uploads';

/** What the file really is, from its first bytes (the name or header could lie). */
export function detectFileType(bytes: Buffer): FileType | null {
  const starts = (...sig: number[]) => sig.every((b, i) => bytes[i] === b);
  if (starts(0xff, 0xd8, 0xff)) return 'image/jpeg';
  if (starts(0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a)) return 'image/png';
  if (starts(0x25, 0x50, 0x44, 0x46, 0x2d)) return 'application/pdf'; // "%PDF-"
  if (starts(0x52, 0x49, 0x46, 0x46) && bytes.subarray(8, 12).toString('ascii') === 'WEBP') return 'image/webp';
  return null;
}

/** https://chat.neuralarc.com — from PUBLIC_BASE_URL, else from the request. */
export function publicBaseUrl(req: Request): string {
  const configured = env.PUBLIC_BASE_URL.trim().replace(/\/+$/, '');
  return configured || `${req.protocol}://${req.get('host')}`;
}

/** Checks and saves one uploaded file; returns its full public link. */
export async function saveFile(folder: FileFolder, body: unknown, baseUrl: string): Promise<string> {
  const dir = filesDir();
  if (!Buffer.isBuffer(body) || body.length === 0) {
    throw AppError.badRequest('Send a photo (JPG, PNG, WebP) or a PDF file');
  }
  if (body.length > MAX_FILE_BYTES) {
    throw new AppError(413, 'FILE_TOO_LARGE', 'The file is too big. The limit is 5 MB.');
  }
  const type = detectFileType(body);
  if (!type) throw AppError.badRequest('Send a photo (JPG, PNG, WebP) or a PDF file');

  const name = `${randomBytes(24).toString('hex')}.${FILE_TYPES[type]}`;
  await mkdir(path.join(dir, folder), { recursive: true });
  // "wx": never overwrite a file (a random name clash is practically impossible anyway).
  await writeFile(path.join(dir, folder, name), body, { flag: 'wx' });
  return `${baseUrl}${FILES_URL_PATH}/${folder}/${name}`;
}

/** Where a stored file is on disk and its type, or null when the name is not one of ours. */
export function storedFile(folder: string, name: string): { dir: string; contentType: FileType } | null {
  const dir = filesDir();
  if (!(FILE_FOLDERS as readonly string[]).includes(folder)) return null;
  const match = STORED_NAME.exec(name);
  if (!match) return null;
  return { dir: path.join(dir, folder), contentType: CONTENT_TYPE_BY_ENDING[match[1] as Ending] };
}
