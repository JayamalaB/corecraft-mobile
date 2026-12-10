import { Router } from 'express';
import rateLimit from 'express-rate-limit';
import { validateBody } from '../shared/middleware/validate.js';
import { authenticate } from '../shared/middleware/authenticate.js';
import { asyncHandler } from '../shared/utils/asyncHandler.js';
import {
  sendOtp,
  verifyOtp,
  refreshTokens,
  logout,
} from '../modules/auth/auth.service.js';
import {
  sendOtpSchema,
  verifyOtpSchema,
  refreshTokenSchema,
} from '../modules/auth/auth.schema.js';

const router = Router();

const otpRateLimit = rateLimit({
  windowMs: 10 * 60 * 1000,
  max: 5,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: { code: 'TOO_MANY_REQUESTS', message: 'Too many OTP requests' } },
});

// POST /api/v1/auth/otp/send
router.post(
  '/otp/send',
  otpRateLimit,
  validateBody(sendOtpSchema),
  asyncHandler(async (req, res) => {
    await sendOtp(req.body.phone, req.body.role);
    res.json({ message: 'OTP sent' });
  }),
);

// POST /api/v1/auth/otp/verify
router.post(
  '/otp/verify',
  otpRateLimit,
  validateBody(verifyOtpSchema),
  asyncHandler(async (req, res) => {
    const result = await verifyOtp(req.body.phone, req.body.otp, req.body.role);
    res.json({
      data: {
        accessToken: result.accessToken,
        refreshToken: result.refreshToken,
        isNewUser: result.isNewUser,
        user: { id: result.user._id, phone: result.user.phone, role: result.user.role },
      },
    });
  }),
);

// POST /api/v1/auth/refresh
router.post(
  '/refresh',
  validateBody(refreshTokenSchema),
  asyncHandler(async (req, res) => {
    const tokens = await refreshTokens(req.body.refreshToken);
    res.json({ data: tokens });
  }),
);

// POST /api/v1/auth/logout
router.post(
  '/logout',
  authenticate,
  validateBody(refreshTokenSchema),
  asyncHandler(async (req, res) => {
    await logout(req.user!.sub, req.body.refreshToken);
    res.json({ message: 'Logged out' });
  }),
);

export default router;
