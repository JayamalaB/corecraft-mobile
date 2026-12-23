import request from 'supertest';
import { vi } from 'vitest';
import type { Express } from 'express';
import { smsProvider } from '../../src/shared/providers/sms.provider.js';

export interface LoginResult {
  accessToken: string;
  refreshToken: string;
  userId: string;
  isNewUser: boolean;
}

// Runs the real OTP flow (send + verify) and returns the tokens.
// The OTP is caught from the mock SMS provider instead of a real SMS.
// Note: each call makes 2 OTP requests, and the limiter allows 5 per test file.
export async function login(
  app: Express,
  phone: string,
  role: 'customer' | 'professional',
): Promise<LoginResult> {
  let sentOtp = '';
  const spy = vi.spyOn(smsProvider, 'sendOtp').mockImplementation(async (_phone, otp) => {
    sentOtp = otp;
  });

  await request(app).post('/api/v1/auth/otp/send').send({ phone, role }).expect(200);
  spy.mockRestore();

  const res = await request(app)
    .post('/api/v1/auth/otp/verify')
    .send({ phone, otp: sentOtp, role })
    .expect(200);

  return {
    accessToken: res.body.data.accessToken,
    refreshToken: res.body.data.refreshToken,
    userId: res.body.data.user.id,
    isNewUser: res.body.data.isNewUser,
  };
}
