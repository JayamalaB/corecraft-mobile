import express, { Router } from 'express';
import { FILE_TYPES, MAX_FILE_BYTES, publicBaseUrl, saveFile } from '../../modules/files/files.service.js';
import { addDocument, attachDocumentFile } from '../../modules/professionals/documents.service.js';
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
import { editQuote, enquiriesForProfessional, sendQuote } from '../../modules/professionals/enquiries.service.js';
import {
  cancelProfileRequest,
  createProfileRequest,
  latestProfileRequest,
} from '../../modules/professionals/requests.service.js';
import {
  JOIN_DOC_TYPES,
  joinOptions,
  registerProfessional,
  type JoinDocType,
} from '../../modules/professionals/registration.service.js';

const router = Router();
router.use(authenticate, requireRole('professional'));

const time = z.string().regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'Use 24-hour time like "09:00"');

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

// GET /api/v1/professional/join-options — skills (active categories), cities (service areas)
// and document types for the join form. Read only.
router.get(
  '/join-options',
  asyncHandler(async (_req, res) => {
    res.json({ data: await joinOptions() });
  }),
);

// POST /api/v1/professional/register — a new partner joins. Creates their record as
// "pending"; the CoreCraft team approves it in the admin panel. The phone comes from the login.
const joinSchema = z
  .object({
    name: z.string().trim().min(2, 'Enter your full name').max(80),
    email: z.union([z.literal(''), z.string().trim().email('Enter a valid email').max(120)]).optional(),
    city: z.string().trim().min(1, 'Pick your city').max(80),
    experienceYears: z.number().int().min(0).max(60),
    skills: z.array(z.string().regex(/^[0-9a-fA-F]{24}$/)).min(1, 'Pick at least one skill').max(10),
    bio: z.string().trim().max(500).optional(),
    address: z.string().trim().max(300).optional(),
    workingDays: z.array(z.enum(WEEKDAYS)).min(1, 'Pick at least one working day').max(7),
    workingFrom: time,
    workingTo: time,
    documents: z
      .array(
        z.object({
          docType: z.enum(Object.keys(JOIN_DOC_TYPES) as [JoinDocType, ...JoinDocType[]]),
          number: z.string().trim().min(3, 'Enter the document number').max(40),
        }),
      )
      .min(1, 'Add at least one ID document')
      .max(6),
  })
  .strict();
router.post(
  '/register',
  validateBody(joinSchema),
  asyncHandler(async (req, res) => {
    const created = await registerProfessional(req.user!.sub, req.body as z.infer<typeof joinSchema>);
    res.status(201).json({ data: { profile: await toAppProfile(created), isRegistered: true } });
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

// GET /api/v1/professional/enquiries — customer enquiries this partner may quote for (skill /
// category, any city, while active and online), plus the ones they already quoted on.
router.get(
  '/enquiries',
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    res.json({ data: await enquiriesForProfessional(found) });
  }),
);

// POST /api/v1/professional/enquiries/:id/quote — send my quote (one per partner per enquiry).
// PUT  /api/v1/professional/enquiries/:id/quote — fix it while the customer hasn't decided.
// Body: { amount: 14000, etaDays: 3, message?: "Includes 4 cameras" }. Both reply like GET /enquiries.
const quoteSchema = z
  .object({
    amount: z.number().int('Enter the amount in whole rupees').min(1, 'Enter an amount').max(10_000_000, 'Amount is too large'),
    etaDays: z.number().int().min(1, 'Enter at least 1 day').max(365, 'Enter 365 days or fewer'),
    message: z.string().trim().max(500, 'Message is too long (500 characters max)').optional(),
  })
  .strict();
router.post(
  '/enquiries/:id/quote',
  validateBody(quoteSchema),
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    res.status(201).json({ data: await sendQuote(found, req.params.id!, req.body as z.infer<typeof quoteSchema>) });
  }),
);
router.put(
  '/enquiries/:id/quote',
  validateBody(quoteSchema),
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    res.json({ data: await editQuote(found, req.params.id!, req.body as z.infer<typeof quoteSchema>) });
  }),
);

// POST /api/v1/professional/documents — add an ID document (type + number), status pending.
// Body: { docType: "pan", number: "ABCDE1234F" }. One of each type.
const documentSchema = z
  .object({
    docType: z.enum(Object.keys(JOIN_DOC_TYPES) as [JoinDocType, ...JoinDocType[]]),
    number: z.string().trim().min(3, 'Enter the document number').max(40),
  })
  .strict();
router.post(
  '/documents',
  validateBody(documentSchema),
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    const body = req.body as z.infer<typeof documentSchema>;
    res.status(201).json({ data: await addDocument(found, body.docType, body.number) });
  }),
);

// POST /api/v1/professional/documents/:docType/file — upload the photo/PDF of one of the
// partner's documents. The body is the file itself (Content-Type image/jpeg, image/png,
// image/webp or application/pdf), max 5 MB. The file is kept on our server; the document's
// fileUrl gets its full link and the document needs approval again (status pending).
router.post(
  '/documents/:docType/file',
  express.raw({ type: Object.keys(FILE_TYPES), limit: MAX_FILE_BYTES }),
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    const docType = req.params.docType;
    if (!/^[a-z_]{2,40}$/.test(docType)) throw AppError.notFound('Document');
    // Check the document exists before keeping any file on disk.
    const documents = Array.isArray(found.documents) ? (found.documents as { docType?: unknown }[]) : [];
    if (!documents.some((d) => d.docType === docType)) throw AppError.notFound('Document');
    const fileUrl = await saveFile('kyc', req.body, publicBaseUrl(req));
    res.json({ data: await attachDocumentFile(found, docType, fileUrl) });
  }),
);

// TODO: implement GET/PUT /availability — toggle online, working days, leaves
router.get('/availability', stub);
// PUT /api/v1/professional/availability — Online/Offline switch and working days/hours.
// Body (any of): { isAvailable: boolean, workingDays: ["Mon", ...], workingFrom: "09:00", workingTo: "18:00" }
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

// Profile/skill changes need the CoreCraft team's approval (31 Dec): the partner sends a
// request (new `partnerrequests` collection); their record changes only when the admin approves.
// GET    /profile-request → { enabled, request: latest or null }
// POST   /profile-request → send one (only the fields that change are kept); one waiting at a time
// DELETE /profile-request → withdraw the waiting one
const profileRequestSchema = z
  .object({
    name: z.string().trim().min(2, 'Enter your full name').max(80).optional(),
    email: z.union([z.literal(''), z.string().trim().email('Enter a valid email').max(120)]).optional(),
    city: z.string().trim().min(1, 'Pick your city').max(80).optional(),
    experienceYears: z.number().int().min(0).max(60).optional(),
    address: z.string().trim().max(300).optional(),
    bio: z.string().trim().max(500).optional(),
    skills: z.array(z.string().regex(/^[0-9a-fA-F]{24}$/)).min(1, 'Pick at least one skill').max(10).optional(),
  })
  .strict()
  .refine((b) => Object.keys(b).length > 0, 'Nothing to change');
router.get(
  '/profile-request',
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    res.json({ data: await latestProfileRequest(found) });
  }),
);
router.post(
  '/profile-request',
  validateBody(profileRequestSchema),
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    const request = await createProfileRequest(found, req.body as z.infer<typeof profileRequestSchema>);
    res.status(201).json({ data: { enabled: true, request } });
  }),
);
router.delete(
  '/profile-request',
  asyncHandler(async (req, res) => {
    const found = await findProfessionalForUser(req.user!.sub);
    if (!found) throw AppError.notFound('Partner profile');
    res.json({ data: { enabled: true, request: await cancelProfileRequest(found) } });
  }),
);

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
