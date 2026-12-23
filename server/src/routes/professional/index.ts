import { Router } from 'express';
import { authenticate, requireRole } from '../../shared/middleware/authenticate.js';
import { AppError } from '../../shared/errors/AppError.js';
import { asyncHandler } from '../../shared/utils/asyncHandler.js';
import {
  earningsForProfessional,
  findProfessionalForUser,
  jobsForProfessional,
  toAppProfile,
} from '../../modules/professionals/professional.service.js';

const router = Router();
router.use(authenticate, requireRole('professional'));

const stub = asyncHandler(async (_req, _res) => {
  throw AppError.notImplemented();
});

// GET /api/v1/professional/me — the logged-in professional's profile.
// profile is null until they finish Registration; the app uses that to pick the next screen.
router.get(
  '/me',
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    const profile = found ? await toAppProfile(found) : null;
    res.json({ data: { profile, isRegistered: profile !== null } });
  }),
);

// GET /api/v1/professional/jobs — bookings assigned to this professional (read only).
router.get(
  '/jobs',
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    res.json({ data: { jobs: await jobsForProfessional(found) } });
  }),
);
router.get('/jobs/:id', stub);
// TODO: implement POST /jobs/:id/status — transition job status (ACCEPT, ON_THE_WAY, etc.)
router.post('/jobs/:id/status', stub);

// TODO: implement GET/PUT /kyc — KYC submission and status
router.get('/kyc', stub);
router.post('/kyc', stub);

// TODO: implement GET/PUT /availability — toggle online, working days, leaves
router.get('/availability', stub);
router.put('/availability', stub);

// GET /api/v1/professional/earnings — earned, paid out and still owed (read only).
router.get(
  '/earnings',
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    res.json({ data: await earningsForProfessional(found) });
  }),
);
router.get('/earnings/history', stub);

// TODO: implement GET/PUT /profile — professional profile
router.get('/profile', stub);
router.put('/profile', stub);

// TODO: implement GET /profile/ratings — reviews received
router.get('/profile/ratings', stub);

export default router;
