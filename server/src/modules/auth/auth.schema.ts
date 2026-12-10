import { z } from 'zod';

export const sendOtpSchema = z.object({
  phone: z
    .string()
    .regex(/^\+91[6-9]\d{9}$/, 'Phone must be a valid Indian mobile number (+91XXXXXXXXXX)'),
  role: z.enum(['customer', 'professional']),
});

export const verifyOtpSchema = z.object({
  phone: z
    .string()
    .regex(/^\+91[6-9]\d{9}$/, 'Phone must be a valid Indian mobile number (+91XXXXXXXXXX)'),
  otp: z.string().length(6, 'OTP must be 6 digits').regex(/^\d+$/),
  role: z.enum(['customer', 'professional']),
});

export const refreshTokenSchema = z.object({
  refreshToken: z.string().min(1),
});

export type SendOtpInput = z.infer<typeof sendOtpSchema>;
export type VerifyOtpInput = z.infer<typeof verifyOtpSchema>;
export type RefreshTokenInput = z.infer<typeof refreshTokenSchema>;
