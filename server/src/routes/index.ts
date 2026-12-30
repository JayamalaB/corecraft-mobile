import { Router } from 'express';
import publicRouter from './public/index.js';
import authRouter from './auth.js';
import customerRouter from './customer/index.js';
import professionalRouter from './professional/index.js';
import adminRouter from './admin/index.js';
import filesRouter from './files.js';

const router = Router();

router.use('/public', publicRouter);
router.use('/files', filesRouter);
router.use('/auth', authRouter);
router.use('/customer', customerRouter);
router.use('/professional', professionalRouter);
router.use('/admin', adminRouter);

export default router;
