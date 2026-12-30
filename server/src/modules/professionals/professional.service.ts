import { Types } from 'mongoose';
import { logger } from '../../shared/utils/logger.js';
import { AppError } from '../../shared/errors/AppError.js';
import { Professional } from './professional.model.js';
import { User } from '../users/user.model.js';

// Everything here reads the admin panel's collections as they are (see the admin team's
// "CoreCraft Database Guide"). Rules followed:
// - Company rule: one database serves many companies. The company always comes from the
//   signed-in professional's own record, and every query is limited to it.
// - Nothing is written back.

type Doc = Record<string, unknown> & { _id: Types.ObjectId };

/**
 * Ways the same Indian mobile number may be stored: our users have "+919876543210",
 * the admin panel may have typed "9876543210" or "919876543210".
 */
export function phoneVariants(phone: string): string[] {
  const digits = phone.replace(/\D/g, '');
  const last10 = digits.slice(-10);
  return [...new Set([phone, `+91${last10}`, `91${last10}`, last10])];
}

/**
 * The professional profile of a logged-in user, or null if they are not registered yet.
 *
 * Profiles created in the admin panel have no userId — they are linked by phone number —
 * so we match on either. A phone is unique only inside a company, so one number may match
 * records in several companies: we prefer a record linked by userId, then an active one.
 * Returned as the raw stored record (lean), because the admin panel's field types differ
 * from our schema.
 */
export async function findProfessionalForUser(userId: string): Promise<Doc | null> {
  if (!Types.ObjectId.isValid(userId)) return null;
  const user = await User.findById(userId).select('phone').lean();
  if (!user) return null;
  const uid = new Types.ObjectId(userId);
  const matches = await Professional.find({
    $or: [{ userId: uid }, { phone: { $in: phoneVariants(user.phone) } }],
  })
    .limit(10)
    .lean<Doc[]>();
  if (matches.length === 0) return null;
  if (matches.length > 1) {
    // TODO(admin team): decide which company a phone that exists in several companies logs into.
    logger.warn({ userId, count: matches.length }, 'Phone matches professionals in several companies');
  }
  return (
    matches.find((m) => String(m.userId) === userId) ?? matches.find((m) => m.status === 'active') ?? matches[0]!
  );
}

/** `{ company }` filter for the professional's company (empty for old records without one). */
export function companyScope(pro: Record<string, unknown>): Record<string, unknown> {
  return pro.company instanceof Types.ObjectId ? { company: pro.company } : {};
}

/** Collections a skill id may point to. The guide says skills are categories. */
const SKILL_COLLECTIONS = ['categories', 'subcategories', 'services'] as const;

/** Names for the skill ids stored on a professional (the names live in `categories`). */
export async function skillNames(skills: unknown, scope: Record<string, unknown> = {}): Promise<string[]> {
  if (!Array.isArray(skills)) return [];
  const ids = skills.filter((s): s is Types.ObjectId => s instanceof Types.ObjectId);
  if (ids.length === 0) return [];
  const names = new Map<string, string>();
  for (const name of SKILL_COLLECTIONS) {
    const missing = ids.filter((id) => !names.has(id.toString()));
    if (missing.length === 0) break;
    const docs = await Professional.db
      .collection(name)
      .find({ _id: { $in: missing }, ...scope }, { projection: { name: 1, title: 1 } })
      .toArray();
    for (const d of docs) {
      const label = (d.name ?? d.title) as unknown;
      if (typeof label === 'string' && label.trim()) names.set(d._id.toString(), label.trim());
    }
  }
  return ids.map((id) => names.get(id.toString())).filter((n): n is string => n !== undefined);
}

/** "123456789012" → "••••9012": the app never needs full ID-document numbers. */
export function maskNumber(value: unknown): unknown {
  if (typeof value !== 'string' || value.length <= 4) return value;
  return `••••${value.slice(-4)}`;
}

/**
 * The stored record plus display helpers, shaped for the app. Nothing is written back.
 * Documents keep the admin's review result (status, rejectReason, reviewedAt) so the partner
 * sees why one was rejected; reviewedBy (an admin's id) is never sent (guide: no admin users).
 */
export async function toAppProfile(doc: Record<string, unknown>): Promise<Record<string, unknown>> {
  const documents = Array.isArray(doc.documents)
    ? doc.documents.map((d: unknown) => {
        if (!d || typeof d !== 'object') return d;
        const { reviewedBy: _admin, ...rest } = d as Record<string, unknown>;
        return { ...rest, number: maskNumber(rest.number) };
      })
    : doc.documents;
  return { ...doc, documents, skillNames: await skillNames(doc.skills, companyScope(doc)) };
}

const str = (v: unknown): string | null => (typeof v === 'string' && v.trim() ? v.trim() : null);
const num = (v: unknown): number => (typeof v === 'number' && Number.isFinite(v) ? v : 0);

/** Money in rupees with paise: 3832.6400000000003 → 3832.64 (adding decimals is never exact). */
const rupees = (v: number): number => Math.round(v * 100) / 100;

/** Payment statuses where the customer's money was received (refunds are subtracted separately). */
const RECEIVED_PAYMENT = ['success', 'refunded', 'partially_refunded'];

/** Money for one booking or one professional, by the guide's rule: paid − refunds − commission. */
interface Money {
  paid: number;
  refunded: number;
  commission: number;
  earning: number;
}

function addUp(payments: Doc[]): Money {
  const received = payments.filter((p) => RECEIVED_PAYMENT.includes(String(p.status)));
  const paid = received.reduce((s, p) => s + num(p.amount), 0);
  const refunded = received.reduce((s, p) => s + num(p.refundAmount), 0);
  const commission = received.reduce((s, p) => s + num(p.commissionAmount), 0);
  return { paid: rupees(paid), refunded: rupees(refunded), commission: rupees(commission), earning: rupees(paid - refunded - commission) };
}

const PAYMENT_FIELDS = { booking: 1, amount: 1, commissionAmount: 1, refundAmount: 1, status: 1, gateway: 1 } as const;

/**
 * The professional's bookings from the admin panel's `bookings` collection, joined with
 * the service name, the customer and the payments. Read only.
 */
export async function jobsForProfessional(pro: Doc): Promise<Record<string, unknown>[]> {
  const db = Professional.db;
  const scope = companyScope(pro);
  const bookings = (await db
    .collection('bookings')
    .find({ professional: pro._id, ...scope })
    .sort({ scheduledAt: -1 })
    .limit(200)
    .toArray()) as Doc[];
  if (bookings.length === 0) return [];

  const idsOf = (field: string) =>
    [...new Set(bookings.map((b) => b[field]).filter((v): v is Types.ObjectId => v instanceof Types.ObjectId).map(String))].map(
      (id) => new Types.ObjectId(id),
    );
  const byId = async (collection: string, ids: Types.ObjectId[], projection: Record<string, 1>) =>
    new Map(
      ((await db.collection(collection).find({ _id: { $in: ids }, ...scope }, { projection }).toArray()) as Doc[]).map(
        (d) => [d._id.toString(), d],
      ),
    );

  const [services, customers, payments] = await Promise.all([
    byId('services', idsOf('service'), { name: 1, bookingType: 1 }),
    byId('customers', idsOf('customer'), { name: 1, phone: 1 }),
    db
      .collection('payments')
      .find({ booking: { $in: bookings.map((b) => b._id) }, ...scope }, { projection: PAYMENT_FIELDS })
      .toArray() as Promise<Doc[]>,
  ]);
  // A booking can have several payments (e.g. part now, the rest later).
  const paymentsByBooking = new Map<string, Doc[]>();
  for (const p of payments) {
    const key = String(p.booking);
    paymentsByBooking.set(key, [...(paymentsByBooking.get(key) ?? []), p]);
  }

  return bookings.map((b) => {
    const service = services.get(String(b.service));
    const customer = customers.get(String(b.customer));
    const bookingPayments = paymentsByBooking.get(b._id.toString()) ?? [];
    const timeline = Array.isArray(b.timeline)
      ? (b.timeline as Record<string, unknown>[]).map((t) => ({ status: t.status, at: t.at, byName: t.byName ?? null }))
      : [];
    const completedStep = timeline.find((t) => t.status === 'completed');
    return {
      id: b._id.toString(),
      code: str(b.code),
      title: str(service?.name) ?? 'Service',
      bookingType: str(service?.bookingType),
      status: str(b.status),
      scheduledAt: b.scheduledAt ?? null,
      completedAt: completedStep?.at ?? (b.status === 'completed' ? b.updatedAt : null),
      city: str(b.city),
      zone: str(b.zone),
      address: str(b.addressText),
      customerNote: str(b.customerNote),
      customerName: str(customer?.name),
      customerPhone: str(customer?.phone),
      basePrice: num(b.basePrice),
      visitCharge: num(b.visitCharge),
      taxAmount: num(b.taxAmount),
      total: rupees(num(b.total)),
      paymentStatus: str(b.paymentStatus),
      payment: bookingPayments.length > 0 ? addUp(bookingPayments) : null,
      timeline,
    };
  });
}

/**
 * Earnings summary by the guide's rule: what a professional is owed =
 * paid by customers − refunds − commission − payouts already made.
 */
export async function earningsForProfessional(pro: Doc): Promise<Record<string, unknown>> {
  const db = Professional.db;
  const scope = companyScope(pro);
  const [payments, payouts] = await Promise.all([
    db.collection('payments').find({ professional: pro._id, ...scope }, { projection: PAYMENT_FIELDS }).toArray() as Promise<Doc[]>,
    db
      .collection('payouts')
      .find({ professional: pro._id, ...scope }, { projection: { amount: 1, method: 1, reference: 1, paidAt: 1 } })
      .sort({ paidAt: -1 })
      .toArray() as Promise<Doc[]>,
  ]);
  const money = addUp(payments);
  const paidOut = payouts.reduce((s, p) => s + num(p.amount), 0);
  return {
    ...money,
    paidOut: rupees(paidOut),
    owed: rupees(money.earning - paidOut),
    payouts: payouts.slice(0, 50).map((p) => ({
      amount: num(p.amount),
      method: str(p.method),
      reference: str(p.reference),
      paidAt: p.paidAt ?? null,
    })),
  };
}

/** Statuses the professional may set, and the status the booking must have first (guide: section 4). */
const NEXT_STATUS = { in_progress: 'assigned', completed: 'in_progress' } as const;
export type ProfessionalJobStatus = keyof typeof NEXT_STATUS;

/**
 * The professional starts or finishes a job: assigned → in_progress → completed.
 *
 * The first write to the shared database, so it follows the admin team's rules exactly:
 * only the professional's own booking in their own company, only an active professional,
 * only the next status in the flow, and every change appends a timeline entry
 * (`{ status, note?, byName, at }`, the shape the admin panel uses). Only `status`,
 * `updatedAt` and `timeline` are touched. The update is conditional on the current
 * status, so a change made by the admin at the same moment is never overwritten.
 */
export async function changeJobStatus(
  pro: Doc,
  idOrCode: string,
  to: ProfessionalJobStatus,
  note?: string,
): Promise<{ status: ProfessionalJobStatus; at: Date }> {
  if (pro.status !== 'active') {
    throw AppError.forbidden('Only active partners can update jobs. Please contact CoreCraft.');
  }
  const bookings = Professional.db.collection('bookings');
  // The app knows jobs by their code ("BK-00012"); the database id also works.
  const which = /^[0-9a-fA-F]{24}$/.test(idOrCode) ? { _id: new Types.ObjectId(idOrCode) } : { code: idOrCode };
  const filter = { ...which, professional: pro._id, ...companyScope(pro) };

  const booking = await bookings.findOne(filter, { projection: { status: 1 } });
  if (!booking) throw AppError.notFound('Job');
  const from = NEXT_STATUS[to];
  if (booking.status !== from) throw AppError.invalidTransition(String(booking.status), to);

  const at = new Date();
  const entry: Record<string, unknown> = { status: to, byName: str(pro.name) ?? 'Professional', at };
  if (note?.trim()) entry.note = note.trim();
  const result = await bookings.updateOne(
    { ...filter, status: from },
    { $set: { status: to, updatedAt: at }, $push: { timeline: entry } } as never,
  );
  if (result.modifiedCount === 0) {
    throw AppError.conflict('This job was just changed by the CoreCraft team. Please refresh.');
  }
  logger.info({ booking: String(booking._id), from, to }, 'Professional changed job status');
  return { status: to, at };
}

/** Days in the admin panel's format, Monday first. */
export const WEEKDAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'] as const;
export type Weekday = (typeof WEEKDAYS)[number];

export interface AvailabilityChange {
  isAvailable?: boolean;
  workingDays?: Weekday[];
  workingFrom?: string; // "09:00"
  workingTo?: string; // "18:00"
}

/**
 * The professional's own availability: the Online/Offline switch (`isAvailable`) and
 * working days and hours (guide: "for example Mon to Sat, 09:00 to 18:00"). Writes only
 * the fields sent, plus `updatedAt`, on their own record in their own company.
 */
export async function setAvailability(pro: Doc, change: AvailabilityChange): Promise<AvailabilityChange> {
  const set: Record<string, unknown> = {};
  if (change.isAvailable !== undefined) set.isAvailable = change.isAvailable;
  if (change.workingDays !== undefined) {
    // Same order and spelling as the admin panel: ["Mon", "Tue", ...].
    set.workingDays = WEEKDAYS.filter((d) => change.workingDays!.includes(d));
  }
  if (change.workingFrom !== undefined) set.workingFrom = change.workingFrom;
  if (change.workingTo !== undefined) set.workingTo = change.workingTo;

  const from = (set.workingFrom ?? pro.workingFrom) as string | undefined;
  const to = (set.workingTo ?? pro.workingTo) as string | undefined;
  if (from && to && from >= to) throw AppError.badRequest('Working hours: "From" must be before "To"');

  const result = await Professional.db
    .collection('professionals')
    .updateOne({ _id: pro._id, ...companyScope(pro) }, { $set: { ...set, updatedAt: new Date() } });
  if (result.matchedCount === 0) throw AppError.notFound('Partner profile');
  logger.info({ professional: String(pro._id), fields: Object.keys(set) }, 'Professional changed availability');
  return set as AvailabilityChange;
}

/**
 * Reviews of the professional (guide: show only reviews with status "visible"), newest
 * first, with the customer's name and the service, plus the star breakdown. Read only.
 */
export async function reviewsForProfessional(pro: Doc): Promise<Record<string, unknown>> {
  const db = Professional.db;
  const scope = companyScope(pro);
  const match = { professional: pro._id, status: 'visible', ...scope };
  const [recent, counts] = await Promise.all([
    db.collection('reviews').find(match).sort({ createdAt: -1 }).limit(20).toArray() as Promise<Doc[]>,
    db.collection('reviews').aggregate<{ _id: number; n: number }>([{ $match: match }, { $group: { _id: '$rating', n: { $sum: 1 } } }]).toArray(),
  ]);

  const ids = (field: string) =>
    [...new Set(recent.map((r) => r[field]).filter((v): v is Types.ObjectId => v instanceof Types.ObjectId).map(String))].map(
      (id) => new Types.ObjectId(id),
    );
  const [customers, bookings] = await Promise.all([
    db.collection('customers').find({ _id: { $in: ids('customer') }, ...scope }, { projection: { name: 1 } }).toArray(),
    db.collection('bookings').find({ _id: { $in: ids('booking') }, ...scope }, { projection: { service: 1 } }).toArray(),
  ]);
  const services = await db
    .collection('services')
    .find({ _id: { $in: bookings.map((b) => b.service).filter((v) => v instanceof Types.ObjectId) }, ...scope }, { projection: { name: 1 } })
    .toArray();
  const nameOf = new Map([...customers, ...services].map((d) => [String(d._id), str(d.name)]));
  const serviceOfBooking = new Map(bookings.map((b) => [String(b._id), String(b.service)]));

  // starCounts[0] = 5 stars … starCounts[4] = 1 star (the order the app shows them).
  const starCounts = [5, 4, 3, 2, 1].map((stars) => counts.filter((c) => Math.round(Number(c._id)) === stars).reduce((s, c) => s + c.n, 0));
  const total = starCounts.reduce((s, n) => s + n, 0);
  const average = total === 0 ? 0 : starCounts.reduce((s, n, i) => s + n * (5 - i), 0) / total;

  return {
    average: Math.round(average * 10) / 10,
    count: total,
    starCounts,
    reviews: recent.map((r) => ({
      rating: num(r.rating),
      comment: str(r.comment),
      customerName: nameOf.get(String(r.customer)) ?? null,
      service: nameOf.get(serviceOfBooking.get(String(r.booking)) ?? '') ?? null,
      createdAt: r.createdAt ?? null,
    })),
  };
}
