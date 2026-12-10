import { Router } from 'express';
import { authenticate, requireRole } from '../../shared/middleware/authenticate.js';
import { AppError } from '../../shared/errors/AppError.js';
import { asyncHandler } from '../../shared/utils/asyncHandler.js';

const router = Router();
router.use(authenticate, requireRole('admin'));

const stub = asyncHandler(async (_req, _res) => {
  throw AppError.notImplemented();
});

// TODO: implement service requests management
router.get('/requests', stub);
router.get('/requests/:id', stub);
router.post('/requests/:id/status', stub);
router.post('/requests/:id/confirm', stub);

// TODO: implement quotation management
router.post('/requests/:id/quotation', stub);
router.put('/requests/:requestId/quotation/:quotationId', stub);

// TODO: implement professional assignment
router.post('/requests/:id/assign', stub);

// TODO: implement user management
router.get('/users', stub);
router.get('/users/:id', stub);
router.put('/users/:id/status', stub);

// TODO: implement professional KYC review
router.get('/kyc', stub);
router.put('/kyc/:id', stub);

// TODO: implement category and service management (CRUD)
router.get('/catalogue/categories', stub);
router.post('/catalogue/categories', stub);
router.put('/catalogue/categories/:id', stub);
router.get('/catalogue/services', stub);
router.post('/catalogue/services', stub);
router.put('/catalogue/services/:id', stub);

export default router;
