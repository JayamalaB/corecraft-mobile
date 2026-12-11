import { Router, Request } from 'express';
import { z } from 'zod';
import { authenticate, requireRole } from '../../shared/middleware/authenticate.js';
import { AppError } from '../../shared/errors/AppError.js';
import { asyncHandler } from '../../shared/utils/asyncHandler.js';
import { validate } from '../../shared/middleware/validate.js';
import { Customer } from '../../modules/customers/customer.model.js';
import { Booking } from '../../modules/bookings/booking.model.js';
import { Enquiry } from '../../modules/enquiries/enquiry.model.js';
import { Review } from '../../modules/reviews/review.model.js';
import { Complaint } from '../../modules/complaints/complaint.model.js';
import { Payment } from '../../modules/payments/payment.model.js';
import { lookupPrice } from '../../modules/catalogue/catalogue.service.js';
import { nextCode } from '../../modules/system/counter.model.js';

const router = Router();
router.use(authenticate, requireRole('customer'));

function customerId(req: Request): string {
  return req.user!.sub;
}

// ── Profile ──────────────────────────────────────────────────────────────────

router.get(
  '/me',
  asyncHandler(async (req, res) => {
    const customer = await Customer.findById(customerId(req))
      .select('-otpCode -otpExpiry -deviceTokens -blockReason -blockedAt -blockedBy')
      .lean();
    if (!customer) throw AppError.notFound('Customer');
    res.json({ data: customer });
  }),
);

const updateProfileSchema = z.object({
  name: z.string().min(1).max(100).optional(),
  email: z.string().email().optional(),
});

router.put(
  '/me',
  validate(updateProfileSchema),
  asyncHandler(async (req, res) => {
    const updates = req.body as z.infer<typeof updateProfileSchema>;
    const customer = await Customer.findByIdAndUpdate(
      customerId(req),
      { $set: updates },
      { new: true, runValidators: true },
    ).select('-otpCode -otpExpiry -deviceTokens -blockReason -blockedAt -blockedBy');
    if (!customer) throw AppError.notFound('Customer');
    res.json({ data: customer });
  }),
);

// ── Addresses ─────────────────────────────────────────────────────────────────

router.get(
  '/me/addresses',
  asyncHandler(async (req, res) => {
    const customer = await Customer.findById(customerId(req)).select('addresses').lean();
    if (!customer) throw AppError.notFound('Customer');
    res.json({ data: customer.addresses });
  }),
);

const addressSchema = z.object({
  label: z.enum(['Home', 'Work', 'Other']).default('Home'),
  line1: z.string().min(1).max(200),
  area: z.string().optional(),
  city: z.string().optional(),
  pincode: z.string().optional(),
  isDefault: z.boolean().default(false),
});

router.post(
  '/me/addresses',
  validate(addressSchema),
  asyncHandler(async (req, res) => {
    const body = req.body as z.infer<typeof addressSchema>;
    const customer = await Customer.findById(customerId(req));
    if (!customer) throw AppError.notFound('Customer');

    if (body.isDefault) {
      customer.addresses.forEach((a) => { a.isDefault = false; });
    }
    // If first address, make it default
    if (customer.addresses.length === 0) body.isDefault = true;

    customer.addresses.push(body as (typeof customer.addresses)[0]);
    await customer.save();
    res.status(201).json({ data: customer.addresses.at(-1) });
  }),
);

router.put(
  '/me/addresses/:addressId',
  validate(addressSchema.partial()),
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

// ── Bookings ──────────────────────────────────────────────────────────────────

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
});

router.post(
  '/bookings',
  validate(createBookingSchema),
  asyncHandler(async (req, res) => {
    const body = req.body as z.infer<typeof createBookingSchema>;

    const pricing = await lookupPrice(body.serviceId, body.city, body.zone);
    const code = await nextCode('BK');

    const booking = await Booking.create({
      code,
      customer: customerId(req),
      service: body.serviceId,
      scheduledAt: new Date(body.scheduledAt),
      addressText: body.addressText,
      city: body.city,
      zone: body.zone,
      customerNote: body.customerNote,
      status: 'pending',
      timeline: [{ status: 'pending', byName: 'Customer', at: new Date() }],
      ...pricing,
    });

    res.status(201).json({ data: booking });
  }),
);

router.get(
  '/bookings/:id',
  asyncHandler(async (req, res) => {
    const booking = await Booking.findOne({ _id: req.params.id, customer: customerId(req) })
      .select('-adminNote')
      .populate('service', 'name icon image bookingType')
      .populate('professional', 'name phone')
      .lean();
    if (!booking) throw AppError.notFound('Booking');
    res.json({ data: booking });
  }),
);

const cancelBookingSchema = z.object({
  reason: z.string().min(1).max(300),
});

router.post(
  '/bookings/:id/cancel',
  validate(cancelBookingSchema),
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
      .select('code status paymentStatus total')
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
  comment: z.string().max(1000).optional(),
});

router.post(
  '/bookings/:id/review',
  validate(reviewSchema),
  asyncHandler(async (req, res) => {
    const { rating, comment } = req.body as z.infer<typeof reviewSchema>;
    const booking = await Booking.findOne({ _id: req.params.id, customer: customerId(req) });
    if (!booking) throw AppError.notFound('Booking');
    if (booking.status !== 'completed') {
      throw AppError.badRequest('Can only review a completed booking');
    }

    const existing = await Review.findOne({ booking: booking._id });
    if (existing) throw AppError.conflict('Review already submitted for this booking');

    if (!booking.professional) throw AppError.badRequest('No professional assigned to this booking');

    const review = await Review.create({
      booking: booking._id,
      customer: customerId(req),
      professional: booking.professional,
      rating,
      comment,
    });

    res.status(201).json({ data: review });
  }),
);

// ── Enquiries ─────────────────────────────────────────────────────────────────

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
  title: z.string().min(1).max(200),
  description: z.string().max(2000).optional(),
  city: z.string().min(1).max(100),
  media: z.array(z.string().url()).max(5).default([]),
});

router.post(
  '/enquiries',
  validate(createEnquirySchema),
  asyncHandler(async (req, res) => {
    const body = req.body as z.infer<typeof createEnquirySchema>;
    const code = await nextCode('ENQ');

    const enquiry = await Enquiry.create({
      code,
      customer: customerId(req),
      service: body.serviceId,
      title: body.title,
      description: body.description,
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
  action: z.enum(['approve', 'reject']),
});

router.post(
  '/enquiries/:id/quotes/:quoteId/respond',
  validate(quoteRespondSchema),
  asyncHandler(async (req, res) => {
    const { action } = req.body as z.infer<typeof quoteRespondSchema>;
    const enquiry = await Enquiry.findOne({ _id: req.params.id, customer: customerId(req) });
    if (!enquiry) throw AppError.notFound('Enquiry');
    if (!['open', 'quoted'].includes(enquiry.status)) {
      throw AppError.badRequest('Enquiry is not open for responses');
    }

    const quote = enquiry.quotes.find((q) => q._id.toString() === req.params.quoteId);
    if (!quote) throw AppError.notFound('Quote');

    quote.customerStatus = action === 'approve' ? 'approved' : 'rejected';

    if (action === 'approve') {
      // Reject all other pending quotes
      enquiry.quotes.forEach((q) => {
        if (q._id.toString() !== req.params.quoteId) q.customerStatus = 'rejected';
      });
      enquiry.status = 'accepted';
    }

    await enquiry.save();
    res.json({ data: enquiry });
  }),
);

// ── Complaints ────────────────────────────────────────────────────────────────

router.get(
  '/complaints',
  asyncHandler(async (req, res) => {
    const complaints = await Complaint.find({ customer: customerId(req) })
      .select('-notes')           // internal notes never sent to app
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
  validate(createComplaintSchema),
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

    const code = await nextCode('CMP');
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

export default router;
