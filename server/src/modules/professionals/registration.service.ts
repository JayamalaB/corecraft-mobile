import mongoose, { Types } from 'mongoose';
import { env } from '../../config/env.js';
import { AppError } from '../../shared/errors/AppError.js';
import { logger } from '../../shared/utils/logger.js';
import { User } from '../users/user.model.js';
import { findProfessionalForUser, WEEKDAYS, type Weekday } from './professional.service.js';

// A new partner joins from the app. Rules followed (admin team's Database Guide):
// - The record has exactly the shape the admin panel creates (checked against a real
//   pending record): no new fields, no index changes.
// - status "pending" and isAvailable false: only the CoreCraft team can approve (guide §2).
// - rating { avg: 0, count: 0 } and document status "pending" are set here, never by the app.
// - The partner never picks a company: the server puts them in the app's company.
// - One mobile number is one partner, in any company (the database's phone index is unique).

/** Document types a partner may add (guide list; "photo" needs a file upload, which is not ready yet). */
export const JOIN_DOC_TYPES = {
  aadhaar: 'Aadhaar card',
  pan: 'PAN card',
  voter_id: 'Voter ID',
  driving_licence: 'Driving licence',
  passport: 'Passport',
  id_proof: 'Other ID proof',
  address_proof: 'Address proof',
  skill_certificate: 'Skill certificate',
  other: 'Other document',
} as const;
export type JoinDocType = keyof typeof JOIN_DOC_TYPES;

type Doc = Record<string, unknown> & { _id: Types.ObjectId };
const db = () => mongoose.connection;
const isActive = { isActive: { $ne: false } }; // guide §6: records are switched off, never deleted

/**
 * The company new partners join. APP_COMPANY_ID picks it (the same setting the app-start
 * check uses); without it, the only company that has app settings.
 */
export async function joinCompany(): Promise<Types.ObjectId> {
  let id: Types.ObjectId | null = null;
  if (Types.ObjectId.isValid(env.APP_COMPANY_ID)) {
    id = new Types.ObjectId(env.APP_COMPANY_ID);
  } else {
    const apps = await db().collection('settings').find({ key: 'app' }, { projection: { company: 1 } }).limit(2).toArray();
    if (apps.length === 1 && apps[0]!.company instanceof Types.ObjectId) id = apps[0]!.company;
  }
  const company = id ? await db().collection('companies').findOne({ _id: id, ...isActive }, { projection: { _id: 1 } }) : null;
  if (!company) {
    logger.error('Joining is off: set APP_COMPANY_ID to an active company');
    throw new AppError(503, 'JOIN_CLOSED', 'Joining from the app is not open right now. Please contact CoreCraft.');
  }
  return company._id as Types.ObjectId;
}

export interface JoinOptions {
  skills: { id: string; name: string }[];
  cities: string[];
  documentTypes: { type: JoinDocType; label: string }[];
}

/** What the join form offers: the company's active categories and cities (read only). */
export async function joinOptions(): Promise<JoinOptions> {
  const company = await joinCompany();
  const [categories, areas] = await Promise.all([
    db().collection('categories').find({ company, ...isActive }, { projection: { name: 1 } }).sort({ name: 1 }).toArray(),
    db().collection('serviceareas').find({ company, ...isActive }, { projection: { city: 1 } }).toArray(),
  ]);
  const cities = [...new Set(areas.map((a) => (typeof a.city === 'string' ? a.city.trim() : '')).filter(Boolean))].sort();
  return {
    skills: categories
      .filter((c) => typeof c.name === 'string' && c.name.trim())
      .map((c) => ({ id: String(c._id), name: (c.name as string).trim() })),
    cities,
    documentTypes: (Object.keys(JOIN_DOC_TYPES) as JoinDocType[]).map((type) => ({ type, label: JOIN_DOC_TYPES[type] })),
  };
}

export interface JoinInput {
  name: string;
  email?: string;
  city: string;
  experienceYears: number;
  skills: string[];
  bio?: string;
  address?: string;
  workingDays: Weekday[];
  workingFrom: string;
  workingTo: string;
  documents: { docType: JoinDocType; number: string }[];
}

/**
 * Creates the partner's `professionals` record, waiting for the CoreCraft team's approval.
 * The phone is the one they logged in with (never typed), stored as 10 digits like the panel.
 */
export async function registerProfessional(userId: string, input: JoinInput): Promise<Doc> {
  if (await findProfessionalForUser(userId)) {
    throw AppError.conflict('This mobile number already has a CoreCraft partner account.');
  }
  const user = await User.findById(userId).select('phone').lean();
  const phone = (user?.phone ?? '').replace(/\D/g, '').slice(-10);
  if (phone.length !== 10) throw AppError.badRequest('Log in again with your mobile number');

  const company = await joinCompany();
  const options = await joinOptions();

  const city = options.cities.find((c) => c.toLowerCase() === input.city.trim().toLowerCase());
  if (!city) throw AppError.badRequest('Pick a city from the list');
  const validSkills = new Set(options.skills.map((s) => s.id));
  const skillIds = [...new Set(input.skills)];
  if (skillIds.some((id) => !validSkills.has(id))) throw AppError.badRequest('Pick your skills from the list');
  if (input.workingFrom >= input.workingTo) throw AppError.badRequest('Working hours: "From" must be before "To"');
  const types = input.documents.map((d) => d.docType);
  if (new Set(types).size !== types.length) throw AppError.badRequest('Each document type can be added only once');

  const now = new Date();
  // Field order as in the admin panel's records; optional text only when filled in.
  const record: Record<string, unknown> = {
    name: input.name.trim(),
    phone,
    ...(input.email?.trim() ? { email: input.email.trim().toLowerCase() } : {}),
    city,
    experienceYears: input.experienceYears,
    ...(input.address?.trim() ? { address: input.address.trim() } : {}),
    ...(input.bio?.trim() ? { bio: input.bio.trim() } : {}),
    skills: skillIds.map((id) => new Types.ObjectId(id)),
    documents: input.documents.map((d) => ({
      docType: d.docType,
      number: d.number.trim(),
      status: 'pending',
      _id: new Types.ObjectId(),
    })),
    status: 'pending',
    isAvailable: false,
    workingDays: WEEKDAYS.filter((d) => input.workingDays.includes(d)),
    workingFrom: input.workingFrom,
    workingTo: input.workingTo,
    rating: { avg: 0, count: 0 },
    createdAt: now,
    updatedAt: now,
    __v: 0,
    company,
  };
  try {
    const { insertedId } = await db().collection('professionals').insertOne(record);
    logger.info({ professional: String(insertedId) }, 'New partner joined (pending approval)');
    return { ...record, _id: insertedId };
  } catch (err) {
    // The database's unique phone index: someone saved this number a moment ago.
    if ((err as { code?: number }).code === 11000) {
      throw AppError.conflict('This mobile number already has a CoreCraft partner account.');
    }
    throw err;
  }
}
