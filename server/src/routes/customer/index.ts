import { Router } from 'express';
import { authenticate, requireRole } from '../../shared/middleware/authenticate.js';
import { AppError } from '../../shared/errors/AppError.js';
import { asyncHandler } from '../../shared/utils/asyncHandler.js';

const router = Router();
router.use(authenticate, requireRole('customer'));

const stub = asyncHandler(async (_req, _res) => {
  throw AppError.notImplemented();
});

// TODO: implement GET/POST /bookings — list and create service requests
router.get('/bookings', stub);
router.post('/bookings', stub);
router.get('/bookings/:id', stub);

// TODO: implement GET /bookings/:id/quotation — view active quotation
router.get('/bookings/:id/quotation', stub);
// TODO: implement POST /bookings/:id/quotation/respond — approve/reject/revision
router.post('/bookings/:id/quotation/respond', stub);

// TODO: implement addresses CRUD
router.get('/addresses', stub);
router.post('/addresses', stub);
router.put('/addresses/:id', stub);
router.delete('/addresses/:id', stub);

// TODO: implement GET/PUT /profile — customer profile
router.get('/profile', stub);
router.put('/profile', stub);

// TODO: implement POST /bookings/:id/review — submit review after COMPLETED
router.post('/bookings/:id/review', stub);

export default router;
