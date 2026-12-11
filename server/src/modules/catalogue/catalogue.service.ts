import { Price } from './price.model.js';
import { getSetting } from '../system/setting.model.js';

interface PricingDefaults {
  defaultTaxPercent: number;
  defaultVisitCharge: number;
}

// DB design: use most specific active row: city+zone → city → global ("")
export async function lookupPrice(serviceId: string, city: string, zone: string) {
  const defaults = await getSetting<PricingDefaults>('pricing', {
    defaultTaxPercent: 18,
    defaultVisitCharge: 199,
  });

  const candidates = await Price.find({
    service: serviceId,
    isActive: true,
    $or: [
      { city, zone },
      { city, zone: '' },
      { city: '', zone: '' },
    ],
  }).lean();

  // Priority: city+zone > city only > global
  const exact = candidates.find((p) => p.city === city && p.zone === zone);
  const cityOnly = candidates.find((p) => p.city === city && p.zone === '');
  const global = candidates.find((p) => p.city === '' && p.zone === '');

  const price = exact ?? cityOnly ?? global;

  const basePrice = price?.basePrice ?? 0;
  const visitCharge = price?.visitCharge ?? defaults.defaultVisitCharge;
  const taxPercent = price?.taxPercent ?? defaults.defaultTaxPercent;
  const taxAmount = Math.round(((basePrice + visitCharge) * taxPercent) / 100);
  const total = basePrice + visitCharge + taxAmount;

  return { basePrice, visitCharge, taxPercent, taxAmount, total };
}
