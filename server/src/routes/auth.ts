import { Router } from 'express';
import rateLimit from 'express-rate-limit';
import { validateBody } from '../shared/middleware/validate.js';
import { authenticate } from '../shared/middleware/authenticate.js';
import { isDevOtpMode } from '../config/env.js';
import { asyncHandler } from '../shared/utils/asyncHandler.js';
import {
  sendOtp,
  verifyOtp,
  refreshTokens,
  logout,
  getCurrentUser,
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
  // Off in dev OTP mode, so repeated local testing from one computer is not blocked.
  skip: () => isDevOtpMode,
});

// POST /api/v1/auth/otp/send
router.post(
  '/otp/send',
  otpRateLimit,
  validateBody(sendOtpSchema),
  asyncHandler(async (req, res) => {
    const { devOtp } = await sendOtp(req.body.phone, req.body.role);
    // devOtp is only present in dev OTP mode; otherwise the reply is just the message.
    res.json({ message: 'OTP sent', ...(devOtp ? { devOtp } : {}) });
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

// GET /api/v1/auth/me — who is logged in (used by the apps on start-up)
router.get(
  '/me',
  authenticate,
  asyncHandler(async (req, res) => {
    const user = await getCurrentUser(req.user!.sub);
    res.json({
      data: {
        user: { id: user._id, phone: user.phone, role: user.role, status: user.status },
      },
    });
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
