import mongoose, { Types } from 'mongoose';
import { env } from '../../config/env.js';
import { logger } from '../../shared/utils/logger.js';

/**
 * The admin panel's `settings` record with key "app" (admin team's guide, section 4):
 * support contact, latest/minimum app versions, forceUpdate and maintenanceMode.
 * Read only. The apps call this before login, so the company cannot come from a user:
 * APP_COMPANY_ID picks it, or the only company that has app settings.
 */
export interface AppSettings {
  android: { latest: string | null; min: string | null };
  ios: { latest: string | null; min: string | null };
  forceUpdate: boolean;
  maintenanceMode: boolean;
  support: { phone: string | null; email: string | null; whatsapp: string | null; hours: string | null };
}

const text = (v: unknown): string | null => (typeof v === 'string' && v.trim() ? v.trim() : null);

export async function getAppSettings(): Promise<AppSettings | null> {
  const filter: Record<string, unknown> = { key: 'app' };
  if (Types.ObjectId.isValid(env.APP_COMPANY_ID)) filter.company = new Types.ObjectId(env.APP_COMPANY_ID);
  const docs = await mongoose.connection.collection('settings').find(filter).limit(2).toArray();
  if (docs.length !== 1) {
    if (docs.length > 1) logger.warn('settings.app exists for several companies: set APP_COMPANY_ID');
    return null;
  }
  const v = (docs[0]!.value ?? {}) as Record<string, unknown>;
  return {
    android: { latest: text(v.androidLatest), min: text(v.androidMin) },
    ios: { latest: text(v.iosLatest), min: text(v.iosMin) },
    forceUpdate: v.forceUpdate === true,
    maintenanceMode: v.maintenanceMode === true,
    support: {
      phone: text(v.supportPhone),
      email: text(v.supportEmail),
      whatsapp: text(v.supportWhatsapp),
      hours: text(v.supportHours),
    },
  };
}

/**
 * The company the apps belong to, for things read before a partner has a record (joining,
 * Terms and Privacy pages): APP_COMPANY_ID, or else the only company that has settings.app.
 * Null when neither gives an active company.
 */
export async function appCompanyId(): Promise<Types.ObjectId | null> {
  const db = mongoose.connection;
  let id: Types.ObjectId | null = null;
  if (Types.ObjectId.isValid(env.APP_COMPANY_ID)) {
    id = new Types.ObjectId(env.APP_COMPANY_ID);
  } else {
    const apps = await db.collection('settings').find({ key: 'app' }, { projection: { company: 1 } }).limit(2).toArray();
    if (apps.length === 1 && apps[0]!.company instanceof Types.ObjectId) id = apps[0]!.company;
  }
  if (!id) return null;
  const company = await db.collection('companies').findOne({ _id: id, isActive: { $ne: false } }, { projection: { _id: 1 } });
  return company ? (company._id as Types.ObjectId) : null;
}
