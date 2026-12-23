import { Schema, model, Document, Types } from 'mongoose';

export type UserRole = 'customer' | 'professional' | 'admin';
export type UserStatus = 'active' | 'blocked';

export interface RefreshTokenEntry {
  hash: string;
  expiresAt: Date;
  createdAt: Date;
}

export interface IUser extends Document {
  _id: Types.ObjectId;
  phone: string;
  role: UserRole;
  status: UserStatus;
  refreshTokens: RefreshTokenEntry[];
  createdAt: Date;
  updatedAt: Date;
}

const refreshTokenSchema = new Schema<RefreshTokenEntry>(
  {
    hash: { type: String, required: true },
    expiresAt: { type: Date, required: true },
    createdAt: { type: Date, default: () => new Date() },
  },
  { _id: false },
);

const userSchema = new Schema<IUser>(
  {
    phone: { type: String, required: true },
    role: { type: String, enum: ['customer', 'professional', 'admin'], required: true },
    status: { type: String, enum: ['active', 'blocked'], default: 'active' },
    refreshTokens: { type: [refreshTokenSchema], default: [] },
  },
  { timestamps: true },
);

// One phone number can hold one account per role (e.g. a customer AND a professional).
userSchema.index({ phone: 1, role: 1 }, { unique: true });

export const User = model<IUser>('User', userSchema);
