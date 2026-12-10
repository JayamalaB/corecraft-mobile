import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { randomInt } from 'crypto';
import { env } from '../../config/env.js';
import { AppError } from '../../shared/errors/AppError.js';
import { smsProvider } from '../../shared/providers/sms.provider.js';
import { OtpRecord } from './auth.model.js';
import { findOrCreateUser, findUserById } from '../users/user.service.js';
import type { UserRole } from '../users/user.model.js';
import type { IUser } from '../users/user.model.js';

const OTP_TTL_SECONDS = 300; // 5 minutes
const OTP_RATE_LIMIT_WINDOW_SECONDS = 600; // 10 minutes
const OTP_MAX_PER_WINDOW = 3;
const ACCESS_TOKEN_TTL = '15m';
const REFRESH_TOKEN_TTL = '30d';
const REFRESH_TOKEN_MAX_PER_USER = 5;

function generateOtp(): string {
  return String(randomInt(100000, 999999));
}

function signAccessToken(userId: string, role: UserRole): string {
  return jwt.sign({ sub: userId, role }, env.JWT_ACCESS_SECRET, { expiresIn: ACCESS_TOKEN_TTL });
}

function signRefreshToken(userId: string, role: UserRole): string {
  return jwt.sign({ sub: userId, role }, env.JWT_REFRESH_SECRET, { expiresIn: REFRESH_TOKEN_TTL });
}

export async function sendOtp(phone: string, role: UserRole): Promise<void> {
  const windowStart = new Date(Date.now() - OTP_RATE_LIMIT_WINDOW_SECONDS * 1000);
  const recentCount = await OtpRecord.countDocuments({
    phone,
    role,
    createdAt: { $gte: windowStart },
  });
  if (recentCount >= OTP_MAX_PER_WINDOW) {
    throw new AppError(429, 'TOO_MANY_REQUESTS', `Max ${OTP_MAX_PER_WINDOW} OTPs per 10 minutes`);
  }

  const otp = generateOtp();
  const otpHash = await bcrypt.hash(otp, 10);
  const expiresAt = new Date(Date.now() + OTP_TTL_SECONDS * 1000);

  await OtpRecord.create({ phone, role, otpHash, expiresAt });
  await smsProvider.sendOtp(phone, otp);
}

export async function verifyOtp(
  phone: string,
  otp: string,
  role: UserRole,
): Promise<{ accessToken: string; refreshToken: string; user: IUser; isNewUser: boolean }> {
  const record = await OtpRecord.findOne({
    phone,
    role,
    expiresAt: { $gt: new Date() },
  }).sort({ createdAt: -1 });

  if (!record) {
    throw new AppError(401, 'INVALID_OTP', 'OTP not found or expired');
  }

  const valid = await bcrypt.compare(otp, record.otpHash);
  if (!valid) {
    record.attempts += 1;
    await record.save();
    throw new AppError(401, 'INVALID_OTP', 'Invalid OTP');
  }

  await OtpRecord.deleteMany({ phone, role });

  const { user, isNew: isNewUser } = await findOrCreateUser(phone, role);

  const accessToken = signAccessToken(user._id.toString(), role);
  const rawRefresh = signRefreshToken(user._id.toString(), role);
  const refreshHash = await bcrypt.hash(rawRefresh, 10);
  const refreshExpiry = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);

  user.refreshTokens.push({ hash: refreshHash, expiresAt: refreshExpiry, createdAt: new Date() });
  if (user.refreshTokens.length > REFRESH_TOKEN_MAX_PER_USER) {
    user.refreshTokens = user.refreshTokens.slice(-REFRESH_TOKEN_MAX_PER_USER);
  }
  await user.save();

  return { accessToken, refreshToken: rawRefresh, user, isNewUser };
}

export async function refreshTokens(
  rawRefreshToken: string,
): Promise<{ accessToken: string; refreshToken: string }> {
  let payload: jwt.JwtPayload;
  try {
    payload = jwt.verify(rawRefreshToken, env.JWT_REFRESH_SECRET) as jwt.JwtPayload;
  } catch {
    throw AppError.unauthorized('Invalid refresh token');
  }

  const user = await findUserById(payload.sub as string);
  if (!user) throw AppError.unauthorized('User not found');

  const now = new Date();
  const matchIndex = (
    await Promise.all(
      user.refreshTokens
        .filter((t) => t.expiresAt > now)
        .map(async (t, i) => {
          const match = await bcrypt.compare(rawRefreshToken, t.hash);
          return match ? i : -1;
        }),
    )
  ).find((i) => i >= 0);

  if (matchIndex === undefined || matchIndex < 0) {
    throw AppError.unauthorized('Refresh token not recognised — please log in again');
  }

  const role = payload['role'] as UserRole;
  const newAccess = signAccessToken(user._id.toString(), role);
  const newRawRefresh = signRefreshToken(user._id.toString(), role);
  const newHash = await bcrypt.hash(newRawRefresh, 10);
  const newExpiry = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);

  // Rotate: remove old token, add new one
  user.refreshTokens.splice(matchIndex, 1, {
    hash: newHash,
    expiresAt: newExpiry,
    createdAt: new Date(),
  });
  await user.save();

  return { accessToken: newAccess, refreshToken: newRawRefresh };
}

export async function logout(userId: string, rawRefreshToken: string): Promise<void> {
  const user = await findUserById(userId);
  if (!user) return;

  const remaining = (
    await Promise.all(
      user.refreshTokens.map(async (t) => {
        const match = await bcrypt.compare(rawRefreshToken, t.hash);
        return match ? null : t;
      }),
    )
  ).filter((t) => t !== null);

  user.refreshTokens = remaining as typeof user.refreshTokens;
  await user.save();
}
