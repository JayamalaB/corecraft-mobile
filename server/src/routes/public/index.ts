import { Router } from 'express';
import { asyncHandler } from '../../shared/utils/asyncHandler.js';
import { AppError } from '../../shared/errors/AppError.js';
import { env } from '../../config/env.js';
import { Category } from '../../modules/catalogue/category.model.js';
import { SubCategory } from '../../modules/catalogue/subcategory.model.js';
import { Service } from '../../modules/catalogue/service.model.js';
import { ServiceArea } from '../../modules/catalogue/servicearea.model.js';
import { lookupPrice } from '../../modules/catalogue/catalogue.service.js';
import { Banner } from '../../modules/content/banner.model.js';
import { Faq } from '../../modules/content/faq.model.js';
import { ContentPage } from '../../modules/content/contentpage.model.js';

const router = Router();

// GET /health
router.get(
  '/health',
  asyncHandler(async (_req, res) => {
    res.json({
      status: 'ok',
      timestamp: new Date().toISOString(),
      uptime: process.uptime(),
    });
  }),
);

// GET /app-config
router.get('/app-config', (_req, res) => {
  res.json({
    data: {
      minVersions: {
        customer: env.MIN_CUSTOMER_APP_VERSION,
        professional: env.MIN_PROFESSIONAL_APP_VERSION,
      },
    },
  });
});

// GET /banners
router.get(
  '/banners',
  asyncHandler(async (_req, res) => {
    const banners = await Banner.find({ isActive: true }).sort({ order: 1 }).lean();
    res.json({ data: banners });
  }),
);

// GET /faqs
router.get(
  '/faqs',
  asyncHandler(async (_req, res) => {
    const faqs = await Faq.find({ isActive: true }).sort({ order: 1 }).lean();
    res.json({ data: faqs });
  }),
);

// GET /pages/:key  (terms, privacy, cancellation_policy, refund_policy, about)
router.get(
  '/pages/:key',
  asyncHandler(async (req, res) => {
    const page = await ContentPage.findOne({ key: req.params.key, isActive: true }).lean();
    if (!page) throw AppError.notFound('Page');
    res.json({ data: page });
  }),
);

// GET /service-areas  — cities the app operates in
router.get(
  '/service-areas',
  asyncHandler(async (_req, res) => {
    const areas = await ServiceArea.find({ isActive: true })
      .select('city state zones.name')
      .sort({ city: 1 })
      .lean();
    res.json({ data: areas });
  }),
);

// GET /catalogue  — all categories with their subcategories and services
router.get(
  '/catalogue',
  asyncHandler(async (_req, res) => {
    const [categories, subcategories, services] = await Promise.all([
      Category.find({ isActive: true }).sort({ order: 1 }).lean(),
      SubCategory.find({ isActive: true }).sort({ order: 1 }).lean(),
      Service.find({ isActive: true }).lean(),
    ]);

    const result = categories.map((cat) => {
      const catSubs = subcategories.filter((s) => s.category.toString() === cat._id.toString());
      const catServices = services.filter((s) => s.category.toString() === cat._id.toString());

      return {
        ...cat,
        subcategories: catSubs.map((sub) => ({
          ...sub,
          services: catServices.filter(
            (s) => s.subCategory?.toString() === sub._id.toString(),
          ),
        })),
        // Services with no subcategory sit directly under the category
        services: catServices.filter((s) => !s.subCategory),
      };
    });

    res.json({ data: result });
  }),
);

// GET /catalogue/categories/:id/services — services for a specific category
router.get(
  '/catalogue/categories/:id/services',
  asyncHandler(async (req, res) => {
    const services = await Service.find({ category: req.params.id, isActive: true })
      .populate('subCategory', 'name')
      .lean();
    res.json({ data: services });
  }),
);

// GET /catalogue/search?q=&city=  — search services by name
router.get(
  '/catalogue/search',
  asyncHandler(async (req, res) => {
    const q = String(req.query.q ?? '').trim();
    if (!q) { res.json({ data: [] }); return; }

    const services = await Service.find({
      isActive: true,
      $text: { $search: q },
    })
      .select('name description icon image bookingType category subCategory')
      .populate('category', 'name icon')
      .limit(20)
      .lean();

    res.json({ data: services });
  }),
);

// GET /catalogue/services/:id — single service detail + price for a city/zone
router.get(
  '/catalogue/services/:id',
  asyncHandler(async (req, res) => {
    const service = await Service.findOne({ _id: req.params.id, isActive: true })
      .populate('category', 'name icon')
      .populate('subCategory', 'name')
      .lean();
    if (!service) throw AppError.notFound('Service');

    // Optional price preview: ?city=Chennai&zone=North
    let pricing: Awaited<ReturnType<typeof lookupPrice>> | null = null;
    if (req.query.city) {
      pricing = await lookupPrice(
        service._id.toString(),
        String(req.query.city),
        String(req.query.zone ?? ''),
      );
    }

    res.json({ data: { service, pricing } });
  }),
);

export default router;
