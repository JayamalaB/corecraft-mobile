import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { env } from '../../config/env.js';
import { AppError } from '../../shared/errors/AppError.js';
import { logger } from '../../shared/utils/logger.js';
import { OtpRecord } from './auth.model.js';
import { Customer } from '../customers/customer.model.js';

const OTP_TTL_MS = 5 * 60 * 1000;
const OTP_RATE_LIMIT = 3;
const OTP_RATE_WINDOW_MS = 10 * 60 * 1000;
const ACCESS_TOKEN_TTL = '8h';

function generateOtp(): string {
  return String(Math.floor(100000 + Math.random() * 900000));
}

export function signAccessToken(customerId: string): string {
  return jwt.sign(
    { sub: customerId, role: 'customer' },
    env.JWT_ACCESS_SECRET,
    { expiresIn: ACCESS_TOKEN_TTL },
  );
}

export async function sendOtp(phone: string): Promise<{ retryAfterSeconds: number }> {
  const since = new Date(Date.now() - OTP_RATE_WINDOW_MS);
  const recentCount = await OtpRecord.countDocuments({ phone, role: 'customer', createdAt: { $gte: since } });
  if (recentCount >= OTP_RATE_LIMIT) {
    throw AppError.tooManyRequests('Too many OTP requests. Try again in 10 minutes.');
  }

  const otp = generateOtp();
  const otpHash = await bcrypt.hash(otp, 10);
  const expiresAt = new Date(Date.now() + OTP_TTL_MS);

  await OtpRecord.create({ phone, role: 'customer', otpHash, expiresAt });

  // Mocked SMS — log OTP for development
  logger.info({ phone, otp }, '📱 [MOCK SMS] OTP for customer login');
  // eslint-disable-next-line no-console
  console.log(`\n🔐 OTP for ${phone}: ${otp}\n`);

  return { retryAfterSeconds: Math.round(OTP_TTL_MS / 1000) };
}

export async function verifyOtp(phone: string, otp: string): Promise<{ accessToken: string; customer: object }> {
  const record = await OtpRecord.findOne({ phone, role: 'customer' }).sort({ createdAt: -1 });
  if (!record) throw AppError.unauthorized('OTP not found or expired. Request a new one.');

  if (record.expiresAt < new Date()) {
    await record.deleteOne();
    throw AppError.unauthorized('OTP expired. Request a new one.');
  }

  if (record.attempts >= 5) {
    await record.deleteOne();
    throw AppError.unauthorized('Too many failed attempts. Request a new OTP.');
  }

  const valid = await bcrypt.compare(otp, record.otpHash);
  if (!valid) {
    await OtpRecord.updateOne({ _id: record._id }, { $inc: { attempts: 1 } });
    throw AppError.unauthorized('Invalid OTP.');
  }

  await record.deleteOne();

  // Find or create customer
  let customer = await Customer.findOne({ phone });
  if (!customer) {
    customer = await Customer.create({ phone, name: phone, status: 'active' });
    logger.info({ phone }, 'New customer created on first OTP verify');
  }

  if (customer.status === 'blocked') {
    throw AppError.forbidden('Your account has been blocked. Contact support.');
  }

  customer.lastLoginAt = new Date();
  await customer.save();

  const accessToken = signAccessToken(customer._id.toString());

  const safeCustomer = {
    _id: customer._id,
    name: customer.name,
    phone: customer.phone,
    email: customer.email,
    status: customer.status,
    lastLoginAt: customer.lastLoginAt,
  };

  return { accessToken, customer: safeCustomer };
}
