import { z } from 'zod';

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'staging', 'production']).default('development'),
  PORT: z.coerce.number().default(3000),
  MONGO_URI: z.string().min(1, 'MONGO_URI is required'),
  // Optional: leave empty to run without Redis (background jobs are then switched off).
  REDIS_URL: z.string().default(''),
  JWT_ACCESS_SECRET: z.string().min(32, 'JWT_ACCESS_SECRET must be at least 32 characters'),
  JWT_REFRESH_SECRET: z.string().min(32, 'JWT_REFRESH_SECRET must be at least 32 characters'),
  CORS_ORIGINS: z.string().default('http://localhost:3001'),
  MIN_CUSTOMER_APP_VERSION: z.string().default('1.0.0'),
  MIN_PROFESSIONAL_APP_VERSION: z.string().default('1.0.0'),
  // Which company's settings.app the apps read before login (support contact, versions,
  // maintenance). Optional while the database has only one company.
  APP_COMPANY_ID: z.string().default(''),
  // Folder where partners' uploaded files (KYC photos) are kept. Empty = the server's own
  // uploads/ folder (server/uploads). Never inside dist/: a deploy replaces dist/.
  FILES_DIR: z.string().default(''),
  // Partner profile/skill change requests (new `partnerrequests` collection, 31 Dec).
  // "on" / "off"; empty = on only in development and tests, so the live server writes
  // nothing there until the admin team agrees and adds PARTNER_REQUESTS=on.
  PARTNER_REQUESTS: z.enum(['on', 'off', '']).default(''),
  // Public address of this server, used to build the full file link saved in the DB
  // (e.g. https://chat.neuralarc.com). Empty = taken from the request.
  PUBLIC_BASE_URL: z.string().default(''),
  // Local testing only, until real SMS is connected: the OTP is returned in the
  // /auth/otp/send response (the app shows it) and the per-IP OTP limit is off.
  // Written as text 'true'/'false' because every .env value is text.
  DEV_OTP_MODE: z
    .enum(['true', 'false'])
    .default('false')
    .transform((value) => value === 'true'),
});

const result = envSchema.safeParse(process.env);

if (!result.success) {
  console.error('❌  Invalid environment variables:');
  console.error(result.error.flatten().fieldErrors);
  process.exit(1);
}

export const env = result.data;
export type Env = typeof env;

// Redis (background job queue) is used only when REDIS_URL is set.
export const isRedisEnabled = env.REDIS_URL.trim() !== '';

// Dev OTP mode can never be on in production, whatever .env says.
export const isDevOtpMode = env.DEV_OTP_MODE && env.NODE_ENV !== 'production';
