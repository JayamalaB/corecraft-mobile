import { User, IUser, UserRole } from './user.model.js';
import { AppError } from '../../shared/errors/AppError.js';

export async function findOrCreateUser(
  phone: string,
  role: UserRole,
): Promise<{ user: IUser; isNew: boolean }> {
  const existing = await User.findOne({ phone, role });
  if (existing) return { user: existing, isNew: false };
  try {
    const user = await User.create({ phone, role });
    return { user, isNew: true };
  } catch (err) {
    // The shared database allows each phone number only once (users.phone is unique),
    // so a number already used for another role cannot get a second account.
    if ((err as { code?: number }).code === 11000) {
      const other = await User.findOne({ phone }).select('role').lean();
      throw AppError.conflict(
        other
          ? `This mobile number is already registered as a ${other.role}. Please use a different number.`
          : 'This mobile number is already registered.',
      );
    }
    throw err;
  }
}

export async function findUserById(id: string): Promise<IUser | null> {
  return User.findById(id);
}

export async function findUserByPhone(phone: string, role: UserRole): Promise<IUser | null> {
  return User.findOne({ phone, role });
}
