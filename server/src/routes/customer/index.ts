import { Router, Request } from 'express';
import { z } from 'zod';
import { authenticate, requireRole } from '../../shared/middleware/authenticate.js';
import { AppError } from '../../shared/errors/AppError.js';
import { asyncHandler } from '../../shared/utils/asyncHandler.js';
import { validateBody } from '../../shared/middleware/validate.js';
import { logger } from '../../shared/utils/logger.js';
import { Customer } from '../../modules/customers/customer.model.js';
import { Booking } from '../../modules/bookings/booking.model.js';
import { Enquiry } from '../../modules/enquiries/enquiry.model.js';
import { Review } from '../../modules/reviews/review.model.js';
import { Complaint } from '../../modules/complaints/complaint.model.js';
import { Payment } from '../../modules/payments/payment.model.js';
import { Service } from '../../modules/catalogue/service.model.js';
import '../../modules/professionals/professional.model.js'; // registers schema for populate
import { Notification } from '../../modules/notifications/notification.model.js';
import { lookupPrice } from '../../modules/catalogue/catalogue.service.js';
import { nextCode } from '../../modules/system/counter.model.js';
import { upload } from '../../shared/middleware/upload.js';

const router = Router();
router.use(authenticate, requireRole('customer'));

function customerId(req: Request): string {
  return req.user!.sub;
}

// â”€â”€ Profile â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

router.get(
  '/me',
  asyncHandler(async (req, res) => {
    const customer = await Customer.findById(customerId(req))
      .select('-otpCode -otpExpiry -deviceTokens -blockReason -blockedAt -blockedBy')
      .lean();
    if (!customer) throw AppError.notFound('Customer');
    logger.info({ customerId: customerId(req), name: customer.name ?? '(null)', phone: customer.phone }, 'ðŸ‘¤ [getProfile] name in DB');
    res.json({ data: customer });
  }),
);

const updateProfileSchema = z.object({
  name: z.string().min(1).max(100).optional(),
  email: z.string().email().optional(),
});

router.put(
  '/me',
  validateBody(updateProfileSchema),
  asyncHandler(async (req, res) => {
    const updates = req.body as z.infer<typeof updateProfileSchema>;
    logger.info({ customerId: customerId(req), updates }, 'ðŸ“ [updateProfile] received');
    const customer = await Customer.findByIdAndUpdate(
      customerId(req),
      { $set: updates },
      { new: true, runValidators: true },
    ).select('-otpCode -otpExpiry -deviceTokens -blockReason -blockedAt -blockedBy');
    if (!customer) throw AppError.notFound('Customer');
    logger.info({ customerId: customerId(req), savedName: customer.name }, 'âœ… [updateProfile] saved');
    res.json({ data: customer });
  }),
);

// â”€â”€ Addresses â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

router.get(
  '/me/addresses',
  asyncHandler(async (req, res) => {
    const customer = await Customer.findById(customerId(req)).select('addresses').lean();
    if (!customer) throw AppError.notFound('Customer');
    res.json({ data: customer.addresses });
  }),
);

const addressSchema = z.object({
  label: z.enum(['Home', 'Work', 'Shop', 'Office', 'Other']).default('Home'),
  line1: z.string().min(1).max(200),
  landmark: z.string().max(200).optional(),
  area: z.string().optional(),
  city: z.string().optional(),
  pincode: z.string().optional(),
  isDefault: z.boolean().default(false),
});

router.post(
  '/me/addresses',
  validateBody(addressSchema),
  asyncHandler(async (req, res) => {
    const body = req.body as z.infer<typeof addressSchema>;
    const customer = await Customer.findById(customerId(req));
    if (!customer) throw AppError.notFound('Customer');

    if (body.isDefault) {
      customer.addresses.forEach((a) => { a.isDefault = false; });
    }
    if (customer.addresses.length === 0) body.isDefault = true;

    customer.addresses.push(body as (typeof customer.addresses)[0]);
    await customer.save();
    res.status(201).json({ data: customer.addresses.at(-1) });
  }),
);

router.put(
  '/me/addresses/:addressId',
  validateBody(addressSchema.partial()),
  asyncHandler(async (req, res) => {
    const body = req.body as Partial<z.infer<typeof addressSchema>>;
    const customer = await Customer.findById(customerId(req));
    if (!customer) throw AppError.notFound('Customer');

    const address = customer.addresses.find(
      (a) => a._id.toString() === req.params.addressId,
    );
    if (!address) throw AppError.notFound('Address');

    if (body.isDefault) {
      customer.addresses.forEach((a) => { a.isDefault = false; });
    }
    Object.assign(address, body);
    await customer.save();
    res.json({ data: address });
  }),
);

router.delete(
  '/me/addresses/:addressId',
  asyncHandler(async (req, res) => {
    const customer = await Customer.findById(customerId(req));
    if (!customer) throw AppError.notFound('Customer');

    const address = customer.addresses.find(
      (a) => a._id.toString() === req.params.addressId,
    );
    if (!address) throw AppError.notFound('Address');

    const wasDefault = address.isDefault;
    const idx = customer.addresses.findIndex((a) => a._id.toString() === req.params.addressId);
    customer.addresses.splice(idx, 1);

    if (wasDefault && customer.addresses.length > 0) {
      customer.addresses[0].isDefault = true;
    }
    await customer.save();
    res.json({ message: 'Address deleted' });
  }),
);

// â”€â”€ Bookings â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

router.get(
  '/bookings',
  asyncHandler(async (req, res) => {
    const page = Math.max(1, Number(req.query.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(req.query.limit) || 10));
    const skip = (page - 1) * limit;

    const filter: Record<string, unknown> = { customer: customerId(req) };
    if (req.query.status) filter.status = req.query.status;

    const [bookings, total] = await Promise.all([
      Booking.find(filter)
        .select('-adminNote')
        .populate('service', 'name icon image bookingType')
        .populate('professional', 'name phone rating')
        .sort({ createdAt: -1 })
        .skip(skip)
        .limit(limit)
        .lean(),
      Booking.countDocuments(filter),
    ]);

    res.json({ data: bookings, meta: { total, page, limit, pages: Math.ceil(total / limit) } });
  }),
);

const createBookingSchema = z.object({
  serviceId: z.string().min(1),
  scheduledAt: z.string().datetime(),
  addressText: z.string().min(1).max(300),
  city: z.string().min(1).max(100),
  zone: z.string().max(100).default(''),
  customerNote: z.string().max(500).optional(),
  paymentMode: z.enum(['online', 'offline']).default('offline'),
});

router.post(
  '/bookings',
  validateBody(createBookingSchema),
  asyncHandler(async (req, res) => {
    const body = req.body as z.infer<typeof createBookingSchema>;
    logger.info({ customerId: customerId(req), serviceId: body.serviceId, city: body.city, scheduledAt: body.scheduledAt }, '📅 [createBooking] step1: start');

    const pricing = await lookupPrice(body.serviceId, body.city, body.zone);
    logger.info({ pricing }, '📅 [createBooking] step2: pricing resolved');

    const code = await nextCode('BK');
    logger.info({ code }, '📅 [createBooking] step3: code generated');

    const booking = await Booking.create({
      code,
      customer: customerId(req),
      service: body.serviceId,
      scheduledAt: new Date(body.scheduledAt),
      addressText: body.addressText,
      city: body.city,
      zone: body.zone,
      customerNote: body.customerNote,
      paymentMode: body.paymentMode,
      status: 'pending',
      timeline: [{ status: 'pending', byName: 'Customer', at: new Date() }],
      ...pricing,
    });
    logger.info({ bookingId: booking._id, code }, '✅ [createBooking] step4: booking created');

    res.status(201).json({ data: booking });
  }),
);

router.get(
  '/bookings/:id',
  asyncHandler(async (req, res) => {
    const booking = await Booking.findOne({ _id: req.params.id, customer: customerId(req) })
      .select('-adminNote')
      .populate('service', 'name icon image bookingType')
      .populate('professional', 'name phone rating')
      .lean();
    if (!booking) throw AppError.notFound('Booking');
    const hasReview = !!(await Review.exists({ booking: booking._id }));
    res.json({ data: { ...booking, hasReview } });
  }),
);

const cancelBookingSchema = z.object({
  reason: z.string().min(1).max(300),
});

router.post(
  '/bookings/:id/cancel',
  validateBody(cancelBookingSchema),
  asyncHandler(async (req, res) => {
    const { reason } = req.body as z.infer<typeof cancelBookingSchema>;
    const booking = await Booking.findOne({ _id: req.params.id, customer: customerId(req) });
    if (!booking) throw AppError.notFound('Booking');

    const cancellable: string[] = ['pending', 'assigned'];
    if (!cancellable.includes(booking.status)) {
      throw AppError.invalidTransition(booking.status, 'cancelled');
    }

    booking.status = 'cancelled';
    booking.cancelReason = reason;
    booking.timeline.push({ status: 'cancelled', note: reason, byName: 'Customer', at: new Date() });
    await booking.save();
    res.json({ data: booking });
  }),
);

router.get(
  '/bookings/:id/payment',
  asyncHandler(async (req, res) => {
    const booking = await Booking.findOne({ _id: req.params.id, customer: customerId(req) })
      .select('code status paymentStatus paymentMode total')
      .lean();
    if (!booking) throw AppError.notFound('Booking');

    const payment = await Payment.findOne({ booking: booking._id })
      .select('-commissionAmount -professional')
      .lean();

    res.json({ data: { booking, payment } });
  }),
);

const reviewSchema = z.object({
  rating: z.number().int().min(1).max(5),
  tags: z.array(z.string().max(50)).max(10).default([]),
  comment: z.string().max(1000).optional(),
});

router.post(
  '/bookings/:id/review',
  validateBody(reviewSchema),
  asyncHandler(async (req, res) => {
    const { rating, tags, comment } = req.body as z.infer<typeof reviewSchema>;
    const booking = await Booking.findOne({ _id: req.params.id, customer: customerId(req) });
    if (!booking) throw AppError.notFound('Booking');
    if (booking.status !== 'completed') {
      throw AppError.badRequest('Can only review a completed booking');
    }

    const existing = await Review.findOne({ booking: booking._id });
    if (existing) throw AppError.conflict('Review already submitted for this booking');

    const review = await Review.create({
      booking: booking._id,
      customer: customerId(req),
      ...(booking.professional ? { professional: booking.professional } : {}),
      rating,
      tags,
      comment,
    });

    res.status(201).json({ data: review });
  }),
);

// â”€â”€ Enquiries â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

router.get(
  '/enquiries',
  asyncHandler(async (req, res) => {
    const page = Math.max(1, Number(req.query.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(req.query.limit) || 10));
    const skip = (page - 1) * limit;

    const filter: Record<string, unknown> = { customer: customerId(req) };
    if (req.query.status) filter.status = req.query.status;

    const [enquiries, total] = await Promise.all([
      Enquiry.find(filter)
        .select('-adminNote -quotes.flagReason')
        .populate('service', 'name icon image')
        .sort({ createdAt: -1 })
        .skip(skip)
        .limit(limit)
        .lean(),
      Enquiry.countDocuments(filter),
    ]);

    res.json({ data: enquiries, meta: { total, page, limit, pages: Math.ceil(total / limit) } });
  }),
);

const createEnquirySchema = z.object({
  serviceId: z.string().min(1),
  title: z.string().min(1).max(200).optional(),
  description: z.string().max(2000).optional(),
  propertyType: z.string().max(50).optional(),
  scheduledAt: z.string().datetime().optional(),
  timeSlot: z.enum(['morning', 'afternoon', 'evening']).optional(),
  addressText: z.string().max(300).optional(),
  city: z.string().min(1).max(100).optional(),
  media: z.array(z.string().url()).max(5).default([]),
});

router.post(
  '/enquiries',
  validateBody(createEnquirySchema),
  asyncHandler(async (req, res) => {
    const body = req.body as z.infer<typeof createEnquirySchema>;

    // Auto-generate title from service name if not provided
    let title = body.title;
    if (!title) {
      const svc = await Service.findById(body.serviceId).select('name').lean();
      title = svc?.name ?? 'Service Request';
    }

    const code = await nextCode('EN');

    const enquiry = await Enquiry.create({
      code,
      customer: customerId(req),
      service: body.serviceId,
      title,
      description: body.description,
      propertyType: body.propertyType,
      scheduledAt: body.scheduledAt ? new Date(body.scheduledAt) : undefined,
      timeSlot: body.timeSlot,
      addressText: body.addressText,
      city: body.city,
      media: body.media,
      status: 'open',
    });

    res.status(201).json({ data: enquiry });
  }),
);

router.get(
  '/enquiries/:id',
  asyncHandler(async (req, res) => {
    const enquiry = await Enquiry.findOne({ _id: req.params.id, customer: customerId(req) })
      .select('-adminNote -quotes.flagReason')
      .populate('service', 'name icon image')
      .lean();
    if (!enquiry) throw AppError.notFound('Enquiry');
    res.json({ data: enquiry });
  }),
);

const quoteRespondSchema = z.object({
  action: z.enum(['approve', 'reject', 'request_changes']),
  note: z.string().max(500).optional(),
});

router.post(
  '/enquiries/:id/quotes/:quoteId/respond',
  validateBody(quoteRespondSchema),
  asyncHandler(async (req, res) => {
    const { action, note } = req.body as z.infer<typeof quoteRespondSchema>;
    const enquiry = await Enquiry.findOne({ _id: req.params.id, customer: customerId(req) });
    if (!enquiry) throw AppError.notFound('Enquiry');
    if (!['open', 'quoted'].includes(enquiry.status)) {
      throw AppError.badRequest('Enquiry is not open for responses');
    }

    const quote = enquiry.quotes.find((q) => q._id.toString() === req.params.quoteId);
    if (!quote) throw AppError.notFound('Quote');

    if (action === 'approve') {
      quote.customerStatus = 'approved';
      enquiry.quotes.forEach((q) => {
        if (q._id.toString() !== req.params.quoteId) q.customerStatus = 'rejected';
      });
      enquiry.status = 'accepted';
    } else if (action === 'reject') {
      quote.customerStatus = 'rejected';
    } else {
      // request_changes â€” mark as revision_requested, add note to description
      quote.customerStatus = 'revision_requested';
      if (note) {
        enquiry.description = enquiry.description
          ? `${enquiry.description}\n\n[Revision request]: ${note}`
          : `[Revision request]: ${note}`;
      }
    }

    await enquiry.save();
    res.json({ data: enquiry });
  }),
);

// ── Media uploads ────────────────────────────────────────────────────────────

function mediaUrl(req: Request, filename: string): string {
  // Use X-Forwarded-Proto from Nginx reverse proxy; fall back to req.protocol
  const proto = req.get('x-forwarded-proto') || req.protocol;
  const host = req.get('x-forwarded-host') || req.get('host');
  return `${proto}://${host}/uploads/${filename}`;
}

router.post(
  '/bookings/:id/media',
  upload.single('file'),
  asyncHandler(async (req, res) => {
    const file = (req as Request & { file?: { filename: string } }).file;
    if (!file) throw AppError.badRequest('No file uploaded');
    const booking = await Booking.findOne({ _id: req.params.id, customer: customerId(req) });
    if (!booking) throw AppError.notFound('Booking');
    if (booking.media.length >= 5) throw AppError.badRequest('Maximum 5 images per booking');
    const url = mediaUrl(req, file.filename);
    booking.media.push(url);
    await booking.save();
    res.json({ data: { url, media: booking.media } });
  }),
);

router.delete(
  '/bookings/:id/media',
  validateBody(z.object({ url: z.string() })),
  asyncHandler(async (req, res) => {
    const { url } = req.body as { url: string };
    const booking = await Booking.findOne({ _id: req.params.id, customer: customerId(req) });
    if (!booking) throw AppError.notFound('Booking');
    booking.media = booking.media.filter((u: string) => u !== url);
    await booking.save();
    res.json({ data: { media: booking.media } });
  }),
);

router.post(
  '/enquiries/:id/media',
  upload.single('file'),
  asyncHandler(async (req, res) => {
    const file = (req as Request & { file?: { filename: string } }).file;
    if (!file) throw AppError.badRequest('No file uploaded');
    const enquiry = await Enquiry.findOne({ _id: req.params.id, customer: customerId(req) });
    if (!enquiry) throw AppError.notFound('Enquiry');
    if (enquiry.media.length >= 5) throw AppError.badRequest('Maximum 5 images per enquiry');
    const url = mediaUrl(req, file.filename);
    enquiry.media.push(url);
    await enquiry.save();
    res.json({ data: { url, media: enquiry.media } });
  }),
);

router.delete(
  '/enquiries/:id/media',
  validateBody(z.object({ url: z.string() })),
  asyncHandler(async (req, res) => {
    const { url } = req.body as { url: string };
    const enquiry = await Enquiry.findOne({ _id: req.params.id, customer: customerId(req) });
    if (!enquiry) throw AppError.notFound('Enquiry');
    enquiry.media = enquiry.media.filter((u: string) => u !== url);
    await enquiry.save();
    res.json({ data: { media: enquiry.media } });
  }),
);

// â”€â”€ Complaints â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

router.get(
  '/complaints',
  asyncHandler(async (req, res) => {
    const complaints = await Complaint.find({ customer: customerId(req) })
      .select('-notes')
      .sort({ createdAt: -1 })
      .lean();
    res.json({ data: complaints });
  }),
);

const createComplaintSchema = z.object({
  bookingId: z.string().optional(),
  subject: z.string().min(1).max(200),
  description: z.string().max(2000).optional(),
  category: z.enum(['service_quality', 'payment', 'behaviour', 'delay', 'other']).default('other'),
});

router.post(
  '/complaints',
  validateBody(createComplaintSchema),
  asyncHandler(async (req, res) => {
    const body = req.body as z.infer<typeof createComplaintSchema>;

    let professionalId: string | undefined;
    if (body.bookingId) {
      const booking = await Booking.findOne({ _id: body.bookingId, customer: customerId(req) })
        .select('professional')
        .lean();
      if (!booking) throw AppError.notFound('Booking');
      professionalId = booking.professional?.toString();
    }

    const code = await nextCode('TK');
    const complaint = await Complaint.create({
      code,
      customer: customerId(req),
      booking: body.bookingId,
      professional: professionalId,
      subject: body.subject,
      description: body.description,
      category: body.category,
      status: 'open',
    });

    res.status(201).json({ data: complaint });
  }),
);

// â”€â”€ Notifications â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

router.get(
  '/notifications',
  asyncHandler(async (req, res) => {
    const page = Math.max(1, Number(req.query.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(req.query.limit) || 20));
    const skip = (page - 1) * limit;

    const [notifications, total, unreadCount] = await Promise.all([
      Notification.find({ customer: customerId(req) })
        .sort({ createdAt: -1 })
        .skip(skip)
        .limit(limit)
        .lean(),
      Notification.countDocuments({ customer: customerId(req) }),
      Notification.countDocuments({ customer: customerId(req), isRead: false }),
    ]);

    res.json({ data: notifications, meta: { total, page, limit, unreadCount } });
  }),
);

router.put(
  '/notifications/:id/read',
  asyncHandler(async (req, res) => {
    await Notification.updateOne(
      { _id: req.params.id, customer: customerId(req) },
      { isRead: true },
    );
    res.json({ message: 'Marked as read' });
  }),
);

router.put(
  '/notifications/read-all',
  asyncHandler(async (req, res) => {
    await Notification.updateMany({ customer: customerId(req), isRead: false }, { isRead: true });
    res.json({ message: 'All notifications marked as read' });
  }),
);

export default router;
