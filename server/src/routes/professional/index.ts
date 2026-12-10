import { Router } from 'express';
import { authenticate, requireRole } from '../../shared/middleware/authenticate.js';
import { AppError } from '../../shared/errors/AppError.js';
import { asyncHandler } from '../../shared/utils/asyncHandler.js';

const router = Router();
router.use(authenticate, requireRole('professional'));

const stub = asyncHandler(async (_req, _res) => {
  throw AppError.notImplemented();
});

// TODO: implement GET /jobs — list assigned jobs
router.get('/jobs', stub);
router.get('/jobs/:id', stub);
// TODO: implement POST /jobs/:id/status — transition job status (ACCEPT, ON_THE_WAY, etc.)
router.post('/jobs/:id/status', stub);

// TODO: implement GET/PUT /kyc — KYC submission and status
router.get('/kyc', stub);
router.post('/kyc', stub);

// TODO: implement GET/PUT /availability — toggle online, working days, leaves
router.get('/availability', stub);
router.put('/availability', stub);

// TODO: implement GET /earnings — earnings summary and history
router.get('/earnings', stub);
router.get('/earnings/history', stub);

// TODO: implement GET/PUT /profile — professional profile
router.get('/profile', stub);
router.put('/profile', stub);

// TODO: implement GET /profile/ratings — reviews received
router.get('/profile/ratings', stub);

export default router;
