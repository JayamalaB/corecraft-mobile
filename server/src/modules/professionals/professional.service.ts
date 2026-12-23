import { Types } from 'mongoose';
import { Professional } from './professional.model.js';
import { User } from '../users/user.model.js';

/**
 * Ways the same Indian mobile number may be stored: our users have "+919876543210",
 * the admin panel may have typed "9876543210" or "919876543210".
 */
export function phoneVariants(phone: string): string[] {
  const digits = phone.replace(/\D/g, '');
  const last10 = digits.slice(-10);
  return [...new Set([phone, `+91${last10}`, `91${last10}`, last10])];
}

/**
 * The professional profile of a logged-in user, or null if they are not registered yet.
 *
 * Profiles created in the admin panel have no userId — they are linked by phone number —
 * so we match on either. Returned as the raw stored record (lean), because the admin
 * panel's field types (e.g. rating) differ from our schema.
 */
export async function findProfessionalForUser(userId: string): Promise<Record<string, unknown> | null> {
  if (!Types.ObjectId.isValid(userId)) return null;
  const user = await User.findById(userId).select('phone').lean();
  if (!user) return null;
  return Professional.findOne({
    $or: [{ userId: new Types.ObjectId(userId) }, { phone: { $in: phoneVariants(user.phone) } }],
  }).lean<Record<string, unknown>>();
}
