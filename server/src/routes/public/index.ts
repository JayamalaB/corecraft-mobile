import { Router } from 'express';
import mongoose from 'mongoose';
import { asyncHandler } from '../../shared/utils/asyncHandler.js';
import { getAllCatalogueWithServices } from '../../modules/catalogue/catalogue.service.js';
import { env } from '../../config/env.js';
import { getAppSettings } from '../../modules/settings/app-settings.service.js';

const router = Router();

// GET /health
router.get(
  '/health',
  asyncHandler(async (_req, res) => {
    res.json({
      status: 'ok',
      // Lets you confirm on a deployed server that MongoDB is reachable too.
      db: mongoose.connection.readyState === 1 ? 'connected' : 'disconnected',
      timestamp: new Date().toISOString(),
      uptime: process.uptime(),
    });
  }),
);

// GET /catalogue
router.get(
  '/catalogue',
  asyncHandler(async (_req, res) => {
    const catalogue = await getAllCatalogueWithServices();
    res.json({ data: catalogue });
  }),
);

// GET /app-config — read by the apps at start (no login needed).
// `app` is the admin panel's settings.app (null if not found); minVersions stays for older apps.
router.get(
  '/app-config',
  asyncHandler(async (_req, res) => {
    res.json({
      data: {
        minVersions: {
          customer: env.MIN_CUSTOMER_APP_VERSION,
          professional: env.MIN_PROFESSIONAL_APP_VERSION,
        },
        app: await getAppSettings(),
      },
    });
  }),
);

export default router;
