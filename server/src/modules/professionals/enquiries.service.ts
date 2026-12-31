import { Types } from 'mongoose';
import { AppError } from '../../shared/errors/AppError.js';
import { logger } from '../../shared/utils/logger.js';
import { Professional } from './professional.model.js';
import { companyScope } from './professional.service.js';

// Enquiries (quotes) — admin team's guide §4: for services with bookingType "enquiry" the
// customer posts a requirement; professionals reply with quotes (amount, message, etaDays).
// One quote per professional per enquiry. Status: open → quoted → accepted (or closed).
// Quotes are stored inside the enquiry: quotes [{ professional, amount, message, etaDays,
// customerStatus, flagged, _id, createdAt }]. Partners send and fix their own quote here
// (decided 31 Dec: one per partner, editable while the customer hasn't decided, no withdraw).

type Doc = Record<string, unknown> & { _id: Types.ObjectId };

/** Enquiry statuses that still take quotes. */
const TAKES_QUOTES = ['open', 'quoted'];

const str = (v: unknown): string | null => (typeof v === 'string' && v.trim() ? v.trim() : null);

/**
 * Services this professional can quote for. Skills are category ids (guide); a skill may
 * also be a subcategory or a service id, so all three are matched.
 */
async function servicesForSkills(pro: Doc, scope: Record<string, unknown>): Promise<Types.ObjectId[]> {
  const skills = Array.isArray(pro.skills) ? pro.skills.filter((s): s is Types.ObjectId => s instanceof Types.ObjectId) : [];
  if (skills.length === 0) return [];
  const docs = await Professional.db
    .collection('services')
    .find(
      { ...scope, $or: [{ _id: { $in: skills } }, { category: { $in: skills } }, { subcategory: { $in: skills } }] },
      { projection: { _id: 1 } },
    )
    .toArray();
  return docs.map((d) => d._id as Types.ObjectId);
}

/**
 * Enquiries for the partner app. Rule decided by the user (30 Dec): partners receive
 * enquiries by **skill / category** only (the admin's "Add Enquiry" form has City as
 * optional, so city does not filter):
 * - open/quoted enquiries in the partner's company, for a service in their skills
 *   (category, subcategory or service) — only while the partner is active and online;
 * - plus every enquiry the partner already quoted on (to follow the customer's answer).
 *
 * Never sent to the app: the customer's details and other professionals' quotes
 * (only how many there are), and the admin's "flagged" mark.
 */
export async function enquiriesForProfessional(pro: Doc): Promise<{ enquiries: Record<string, unknown>[]; canQuote: boolean }> {
  const db = Professional.db;
  const scope = companyScope(pro);
  const canQuote = pro.status === 'active' && pro.isAvailable === true;

  const or: Record<string, unknown>[] = [{ 'quotes.professional': pro._id }];
  if (canQuote) {
    const services = await servicesForSkills(pro, scope);
    if (services.length > 0) or.push({ status: { $in: TAKES_QUOTES }, service: { $in: services } });
  }
  const found = (await db
    .collection('enquiries')
    .find({ ...scope, $or: or })
    .sort({ createdAt: -1 })
    .limit(100)
    .toArray()) as Doc[];

  const mineOf = (e: Doc) =>
    (Array.isArray(e.quotes) ? (e.quotes as Doc[]) : []).find((q) => String(q.professional) === pro._id.toString());
  const enquiries = found;

  const serviceIds = [...new Set(enquiries.map((e) => String(e.service)))].filter(Types.ObjectId.isValid);
  const services = new Map(
    (
      await db
        .collection('services')
        .find({ _id: { $in: serviceIds.map((id) => new Types.ObjectId(id)) }, ...scope }, { projection: { name: 1 } })
        .toArray()
    ).map((s) => [s._id.toString(), str(s.name)]),
  );

  return {
    canQuote,
    enquiries: enquiries.map((e) => {
      const quotes = Array.isArray(e.quotes) ? (e.quotes as Doc[]) : [];
      const mine = mineOf(e);
      return {
        id: e._id.toString(),
        code: str(e.code),
        title: str(e.title) ?? 'Enquiry',
        description: str(e.description),
        service: services.get(String(e.service)) ?? null,
        city: str(e.city),
        status: str(e.status),
        createdAt: e.createdAt ?? null,
        mediaCount: Array.isArray(e.media) ? e.media.length : 0,
        quoteCount: quotes.length,
        myQuote: mine
          ? {
              amount: typeof mine.amount === 'number' ? mine.amount : 0,
              etaDays: typeof mine.etaDays === 'number' ? mine.etaDays : null,
              message: str(mine.message),
              customerStatus: str(mine.customerStatus) ?? 'pending',
              createdAt: mine.createdAt ?? null,
            }
          : null,
      };
    }),
  };
}

export interface QuoteInput {
  amount: number; // whole rupees
  etaDays: number;
  message?: string;
}

/** The partner's quote in this enquiry (one per partner). */
const myQuoteFilter = (pro: Doc) => ({ professional: pro._id });

/**
 * Sends the partner's quote: added inside the enquiry in the admin panel's format
 * ({ _id, professional, amount, message, etaDays, customerStatus "pending", flagged false,
 * createdAt }), and an "open" enquiry becomes "quoted" (guide: open → quoted → accepted).
 * Only for active + online partners, for an open/quoted enquiry in their skills, once.
 */
export async function sendQuote(pro: Doc, enquiryId: string, input: QuoteInput) {
  if (pro.status !== 'active') throw AppError.forbidden('Your account must be approved before you can send quotes.');
  if (pro.isAvailable !== true) throw AppError.forbidden('Go online to send quotes.');
  if (!Types.ObjectId.isValid(enquiryId)) throw AppError.notFound('Enquiry');
  const db = Professional.db;
  const scope = companyScope(pro);
  const _id = new Types.ObjectId(enquiryId);
  const services = await servicesForSkills(pro, scope);

  const enquiry = (await db.collection('enquiries').findOne({ _id, ...scope, service: { $in: services } })) as Doc | null;
  if (!enquiry) throw AppError.notFound('Enquiry');

  const now = new Date();
  const result = await db.collection('enquiries').updateOne(
    // The filter makes it safe: never a second quote, even if two taps arrive together.
    { _id, ...scope, status: { $in: TAKES_QUOTES }, quotes: { $not: { $elemMatch: myQuoteFilter(pro) } } },
    {
      $push: {
        quotes: {
          _id: new Types.ObjectId(),
          professional: pro._id,
          amount: input.amount,
          message: input.message?.trim() ?? '',
          etaDays: input.etaDays,
          customerStatus: 'pending',
          flagged: false,
          createdAt: now,
        },
      } as never,
      $set: { updatedAt: now },
    },
  );
  if (result.matchedCount === 0) {
    const quoted = (Array.isArray(enquiry.quotes) ? (enquiry.quotes as Doc[]) : []).some(
      (q) => String(q.professional) === pro._id.toString(),
    );
    throw AppError.conflict(
      quoted ? 'You have already sent a quote for this enquiry.' : 'This enquiry is no longer taking quotes.',
    );
  }
  await db.collection('enquiries').updateOne({ _id, status: 'open' }, { $set: { status: 'quoted' } });
  logger.info({ professional: String(pro._id), enquiry: enquiryId, amount: input.amount }, 'Professional sent a quote');
  return enquiriesForProfessional(pro);
}

/**
 * Fixes the partner's own quote (amount, days, message) while the customer hasn't decided
 * and the enquiry still takes quotes. Same fields, nothing new is added.
 */
export async function editQuote(pro: Doc, enquiryId: string, input: QuoteInput) {
  if (pro.status !== 'active') throw AppError.forbidden('Your account must be approved before you can change quotes.');
  if (!Types.ObjectId.isValid(enquiryId)) throw AppError.notFound('Enquiry');
  const db = Professional.db;
  const scope = companyScope(pro);
  const _id = new Types.ObjectId(enquiryId);

  const enquiry = (await db.collection('enquiries').findOne({ _id, ...scope, 'quotes.professional': pro._id })) as Doc | null;
  if (!enquiry) throw AppError.notFound('Your quote');

  const result = await db.collection('enquiries').updateOne(
    {
      _id,
      ...scope,
      status: { $in: TAKES_QUOTES },
      quotes: { $elemMatch: { ...myQuoteFilter(pro), customerStatus: { $nin: ['approved', 'rejected'] } } },
    },
    {
      $set: {
        'quotes.$.amount': input.amount,
        'quotes.$.etaDays': input.etaDays,
        'quotes.$.message': input.message?.trim() ?? '',
        updatedAt: new Date(),
      },
    },
  );
  if (result.matchedCount === 0) {
    throw AppError.conflict('The customer has already decided, so this quote can no longer be changed.');
  }
  logger.info({ professional: String(pro._id), enquiry: enquiryId, amount: input.amount }, 'Professional changed a quote');
  return enquiriesForProfessional(pro);
}
