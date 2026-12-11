import { Router } from 'express';
import { z } from 'zod';
import rateLimit from 'express-rate-limit';
import { sendOtp, verifyOtp } from '../modules/auth/auth.service.js';
import { asyncHandler } from '../shared/utils/asyncHandler.js';
import { validate } from '../shared/middleware/validate.js';

const router = Router();

const otpLimiter = rateLimit({ windowMs: 10 * 60 * 1000, max: 10 });

const sendSchema = z.object({
  body: z.object({ phone: z.string().min(10).max(15) }),
});
const verifySchema = z.object({
  body: z.object({ phone: z.string().min(10).max(15), otp: z.string().length(6) }),
});

router.post(
  '/otp/send',
  otpLimiter,
  validate(sendSchema),
  asyncHandler(async (req, res) => {
    const { retryAfterSeconds } = await sendOtp(req.body.phone as string);
    res.json({ message: 'OTP sent', retryAfterSeconds });
  }),
);

router.post(
  '/otp/verify',
  validate(verifySchema),
  asyncHandler(async (req, res) => {
    const { phone, otp } = req.body as { phone: string; otp: string };
    const result = await verifyOtp(phone, otp);
    res.json(result);
  }),
);

export default router;
