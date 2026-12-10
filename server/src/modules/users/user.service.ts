import { User, IUser, UserRole } from './user.model.js';

export async function findOrCreateUser(
  phone: string,
  role: UserRole,
): Promise<{ user: IUser; isNew: boolean }> {
  const existing = await User.findOne({ phone, role });
  if (existing) return { user: existing, isNew: false };
  const user = await User.create({ phone, role });
  return { user, isNew: true };
}

export async function findUserById(id: string): Promise<IUser | null> {
  return User.findById(id);
}

export async function findUserByPhone(phone: string, role: UserRole): Promise<IUser | null> {
  return User.findOne({ phone, role });
}
