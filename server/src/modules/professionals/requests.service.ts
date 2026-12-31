import { Types } from 'mongoose';
import { env } from '../../config/env.js';
import { AppError } from '../../shared/errors/AppError.js';
import { logger } from '../../shared/utils/logger.js';
import { Professional } from './professional.model.js';
import { companyScope, skillNames } from './professional.service.js';
import { joinOptions } from './registration.service.js';

// Partner change requests (decided by the user, 31 Dec): a partner's profile and skill edits
// wait for the CoreCraft team's approval. They are kept in a NEW collection
// `partnerrequests` (one ticket per request); the partner's real record is NOT changed.
// The admin panel (admin team) shows the tickets and, on Approve, copies `changes.*.to`
// into the professional's record.
//
// Ticket: { professional, type: 'profile_change', changes: { <field>: { from, to } },
//           status: 'pending' | 'approved' | 'rejected' | 'cancelled',
//           rejectReason?, reviewedBy?, reviewedAt?, createdAt, updatedAt, company? }
// Only one pending ticket per partner. Never deleted (cancel = status "cancelled").
//
// Off on the live server until the admin team agrees (PARTNER_REQUESTS=on in .env), so
// nothing is written to the shared DB before that.

type Doc = Record<string, unknown> & { _id: Types.ObjectId };

export const REQUEST_FIELDS = ['name', 'email', 'city', 'experienceYears', 'address', 'bio', 'skills'] as const;
export type RequestField = (typeof REQUEST_FIELDS)[number];

const LABELS: Record<RequestField, string> = {
  name: 'Name',
  email: 'Email',
  city: 'City',
  experienceYears: 'Experience (years)',
  address: 'Address',
  bio: 'About',
  skills: 'Skills',
};

export interface ProfileChangeInput {
  name?: string;
  email?: string;
  city?: string;
  experienceYears?: number;
  address?: string;
  bio?: string;
  skills?: string[];
}

type Change = { from: unknown; to: unknown };

const collection = () => Professional.db.collection('partnerrequests');

/** On when PARTNER_REQUESTS=on; with no setting, on only in development and tests. */
export function requestsEnabled(): boolean {
  if (env.PARTNER_REQUESTS === 'on') return true;
  if (env.PARTNER_REQUESTS === 'off') return false;
  return env.NODE_ENV === 'development' || env.NODE_ENV === 'test';
}

function assertEnabled() {
  if (!requestsEnabled()) {
    throw new AppError(503, 'REQUESTS_OFF', 'Editing your profile in the app opens soon. For now, please contact the CoreCraft team.');
  }
}

const text = (v: unknown): string => (typeof v === 'string' ? v.trim() : '');
const sameIds = (a: string[], b: string[]) => a.length === b.length && [...a].sort().join() === [...b].sort().join();

/** Field → { from, to } for the fields that really change. Checks city and skills against the lists. */
async function changesFor(pro: Doc, input: ProfileChangeInput): Promise<Partial<Record<RequestField, Change>>> {
  const changes: Partial<Record<RequestField, Change>> = {};
  const needLists = input.city !== undefined || input.skills !== undefined;
  const options = needLists ? await joinOptions() : null;

  if (input.name !== undefined && input.name.trim() !== text(pro.name)) {
    changes.name = { from: text(pro.name) || null, to: input.name.trim() };
  }
  if (input.email !== undefined) {
    const to = input.email.trim().toLowerCase();
    if (to !== text(pro.email).toLowerCase()) changes.email = { from: text(pro.email) || null, to: to || null };
  }
  if (input.city !== undefined) {
    const city = options!.cities.find((c) => c.toLowerCase() === input.city!.trim().toLowerCase());
    if (!city) throw AppError.badRequest('Pick a city from the list');
    if (city !== text(pro.city)) changes.city = { from: text(pro.city) || null, to: city };
  }
  if (input.experienceYears !== undefined && input.experienceYears !== pro.experienceYears) {
    changes.experienceYears = { from: typeof pro.experienceYears === 'number' ? pro.experienceYears : null, to: input.experienceYears };
  }
  if (input.address !== undefined && input.address.trim() !== text(pro.address)) {
    changes.address = { from: text(pro.address) || null, to: input.address.trim() || null };
  }
  if (input.bio !== undefined && input.bio.trim() !== text(pro.bio)) {
    changes.bio = { from: text(pro.bio) || null, to: input.bio.trim() || null };
  }
  if (input.skills !== undefined) {
    const valid = new Set(options!.skills.map((s) => s.id));
    const to = [...new Set(input.skills)];
    if (to.some((id) => !valid.has(id))) throw AppError.badRequest('Pick your skills from the list');
    const from = (Array.isArray(pro.skills) ? pro.skills : []).map(String);
    if (!sameIds(from, to)) {
      changes.skills = { from: from.map((id) => new Types.ObjectId(id)), to: to.map((id) => new Types.ObjectId(id)) };
    }
  }
  return changes;
}

/** A ticket shaped for the app: changes as a list with labels, skill ids turned into names. */
async function toAppRequest(ticket: Doc, scope: Record<string, unknown>) {
  const stored = (ticket.changes ?? {}) as Partial<Record<RequestField, Change>>;
  const changes = [];
  for (const field of REQUEST_FIELDS) {
    const change = stored[field];
    if (!change) continue;
    const show = async (v: unknown) => (field === 'skills' ? (await skillNames(v, scope)).join(', ') : v);
    changes.push({ field, label: LABELS[field], from: await show(change.from), to: await show(change.to) });
  }
  return {
    id: ticket._id.toString(),
    status: text(ticket.status) || 'pending',
    changes,
    rejectReason: text(ticket.rejectReason) || null,
    createdAt: ticket.createdAt ?? null,
    reviewedAt: ticket.reviewedAt ?? null,
  };
}

/** The partner's latest request (any status), for the Profile banner. */
export async function latestProfileRequest(pro: Doc) {
  const enabled = requestsEnabled();
  if (!enabled) return { enabled, request: null };
  const scope = companyScope(pro);
  const ticket = (await collection()
    .find({ professional: pro._id, type: 'profile_change', ...scope })
    .sort({ createdAt: -1 })
    .limit(1)
    .next()) as Doc | null;
  return { enabled, request: ticket ? await toAppRequest(ticket, scope) : null };
}

/** Sends a change request. The partner's record stays as it is until the admin approves. */
export async function createProfileRequest(pro: Doc, input: ProfileChangeInput) {
  assertEnabled();
  const scope = companyScope(pro);
  const waiting = await collection().findOne({ professional: pro._id, type: 'profile_change', status: 'pending', ...scope });
  if (waiting) throw AppError.conflict('You already have a change request waiting for the CoreCraft team.');

  const changes = await changesFor(pro, input);
  if (Object.keys(changes).length === 0) throw AppError.badRequest('Nothing changed');

  const now = new Date();
  const ticket = {
    professional: pro._id,
    type: 'profile_change',
    changes,
    status: 'pending',
    createdAt: now,
    updatedAt: now,
    ...scope,
  };
  const { insertedId } = await collection().insertOne(ticket);
  logger.info({ professional: String(pro._id), fields: Object.keys(changes) }, 'Partner sent a profile change request');
  return toAppRequest({ ...ticket, _id: insertedId }, scope);
}

/** Withdraws the partner's waiting request (kept as "cancelled", never deleted). */
export async function cancelProfileRequest(pro: Doc) {
  assertEnabled();
  const result = await collection().findOneAndUpdate(
    { professional: pro._id, type: 'profile_change', status: 'pending', ...companyScope(pro) },
    { $set: { status: 'cancelled', updatedAt: new Date() } },
    { returnDocument: 'after' },
  );
  if (!result) throw AppError.notFound('Waiting change request');
  logger.info({ professional: String(pro._id) }, 'Partner cancelled a profile change request');
  return toAppRequest(result as Doc, companyScope(pro));
}
