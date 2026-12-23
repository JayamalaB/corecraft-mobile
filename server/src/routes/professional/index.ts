import { Router } from 'express';
import { authenticate, requireRole } from '../../shared/middleware/authenticate.js';
import { AppError } from '../../shared/errors/AppError.js';
import { asyncHandler } from '../../shared/utils/asyncHandler.js';
import { z } from 'zod';
import { validateBody } from '../../shared/middleware/validate.js';
import {
  changeJobStatus,
  earningsForProfessional,
  findProfessionalForUser,
  jobsForProfessional,
  reviewsForProfessional,
  WEEKDAYS,
  setAvailability,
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
// POST /api/v1/professional/jobs/:id/status — start or finish a job (:id = booking code or id).
// Body: { status: "in_progress" | "completed", note?: string }
const jobStatusSchema = z.object({
  status: z.enum(['in_progress', 'completed']),
  note: z.string().trim().max(500).optional(),
});
router.post(
  '/jobs/:id/status',
  validateBody(jobStatusSchema),
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    const body = req.body as z.infer<typeof jobStatusSchema>;
    res.json({ data: await changeJobStatus(found, req.params.id!, body.status, body.note) });
  }),
);

// TODO: implement GET/PUT /kyc — KYC submission and status
router.get('/kyc', stub);
router.post('/kyc', stub);

// TODO: implement GET/PUT /availability — toggle online, working days, leaves
router.get('/availability', stub);
// PUT /api/v1/professional/availability — Online/Offline switch and working days/hours.
// Body (any of): { isAvailable: boolean, workingDays: ["Mon", ...], workingFrom: "09:00", workingTo: "18:00" }
const time = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'Use 24-hour time like "09:00"');
const availabilitySchema = z
  .object({
    isAvailable: z.boolean().optional(),
    workingDays: z.array(z.enum(WEEKDAYS)).min(1, 'Pick at least one working day').max(7).optional(),
    workingFrom: time.optional(),
    workingTo: time.optional(),
  })
  .strict()
  .refine((b) => Object.keys(b).length > 0, 'Nothing to change');
router.put(
  '/availability',
  validateBody(availabilitySchema),
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    const body = req.body as z.infer<typeof availabilitySchema>;
    res.json({ data: await setAvailability(found, body) });
  }),
);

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
router.get(
  '/profile/ratings',
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    res.json({ data: await reviewsForProfessional(found) });
  }),
);

export default router;
