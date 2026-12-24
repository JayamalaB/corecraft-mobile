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

function generateOtp(phone: string): string {
  // Use last 4 digits of phone padded to 6 digits (e.g. 9879 → 009879)
  const digits = phone.replace(/\D/g, '');
  return digits.slice(-4).padStart(6, '0');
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

  const otp = generateOtp(phone);
  const otpHash = await bcrypt.hash(otp, 10);
  const expiresAt = new Date(Date.now() + OTP_TTL_MS);

  await OtpRecord.create({ phone, role: 'customer', otpHash, expiresAt });

  // Mocked SMS — log OTP for development
  logger.info({ phone, otp }, '📱 [MOCK SMS] OTP for customer login');
  // eslint-disable-next-line no-console
  console.log(`\n🔐 OTP for ${phone}: ${otp}\n`);

  return { retryAfterSeconds: Math.round(OTP_TTL_MS / 1000) };
}

export async function verifyOtp(phone: string, otp: string): Promise<{ accessToken: string; isNewCustomer: boolean; customer: object }> {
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

  // Normalise phone: the app always sends +91XXXXXXXXXX; admin panel may store without country code.
  // Search both forms so an admin-created record is found on first OTP login.
  const shortPhone = phone.replace(/^\+91/, '');
  let customer = await Customer.findOne({ phone: { $in: [phone, shortPhone] } });
  let isNewCustomer = false;
  if (!customer) {
    customer = await Customer.create({ phone, name: phone, status: 'active' });
    isNewCustomer = true;
    logger.info({ phone }, 'New customer created on first OTP verify');
  } else if (customer.phone !== phone) {
    // Migrate the stored phone to the canonical +91 form
    logger.info({ phone, storedPhone: customer.phone, name: customer.name ?? '(null)' }, '🔄 [verifyOtp] migrating phone, existing customer name');
    customer.phone = phone;
  } else {
    logger.info({ phone, name: customer.name ?? '(null)' }, '✅ [verifyOtp] existing customer found');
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

  return { accessToken, isNewCustomer, customer: safeCustomer };
}
