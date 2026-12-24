import { Types } from 'mongoose';
import { Professional } from './professional.model.js';
import { companyScope } from './professional.service.js';

// Enquiries (quotes) — admin team's guide §4: for services with bookingType "enquiry" the
// customer posts a requirement; professionals reply with quotes (amount, message, etaDays).
// One quote per professional per enquiry. Status: open → quoted → accepted (or closed).
// Quotes are stored inside the enquiry: quotes [{ professional, amount, message, etaDays,
// customerStatus, flagged, _id, createdAt }]. Read only here.

type Doc = Record<string, unknown> & { _id: Types.ObjectId };

/** Enquiry statuses that still take quotes. */
const TAKES_QUOTES = ['open', 'quoted'];

const str = (v: unknown): string | null => (typeof v === 'string' && v.trim() ? v.trim() : null);
const same = (a: unknown, b: unknown) => String(a ?? '').trim().toLowerCase() === String(b ?? '').trim().toLowerCase();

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
 * Enquiries for the partner app, following the admin panel's settings.matching
 * (matchSkill, matchLocation, matchAvailability):
 * - open/quoted enquiries in the partner's company, for a service in their skills, in their
 *   city — only while the partner is active and online;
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
  if (canQuote && str(pro.city)) {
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
  // City is plain text in both records ("Pollachi"), so it is compared here, ignoring case.
  const enquiries = found.filter((e) => mineOf(e) !== undefined || same(e.city, pro.city));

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
