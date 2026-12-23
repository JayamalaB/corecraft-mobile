import { Schema, model, Document, Types } from 'mongoose';

export type PartnerType = 'freelancer' | 'service_provider' | 'company' | 'installation_team';
export type KycStatus = 'pending' | 'under_review' | 'verified' | 'rejected';

export interface IServiceArea {
  base: { type: 'Point'; coordinates: [number, number] };
  radiusKm: number;
  areas: string[];
}

export interface IAvailability {
  online: boolean;
  workingDays: number[];
  hours: { from: string; to: string };
  leaves: Date[];
}

export interface IProfessional extends Document {
  _id: Types.ObjectId;
  userId?: Types.ObjectId;
  phone?: string;
  name: string;
  partnerType: PartnerType;
  skills: string[];
  experienceYears: number;
  serviceArea?: IServiceArea;
  availability: IAvailability;
  kycStatus: KycStatus;
  rating: { average: number; count: number };
  createdAt: Date;
  updatedAt: Date;
}

// NOTE: the `professionals` collection is shared with the CoreCraft admin panel, which
// creates professionals with `phone` (and no `userId`). So:
//  - userId is optional, and its unique index is SPARSE (records without userId are
//    ignored) — a plain unique index would stop the admin adding a 2nd professional.
//  - phone is declared so queries on it are not stripped (strictQuery) — no index here,
//    the admin panel owns this collection's indexes.
// TODO(admin-sync): align the remaining fields with the admin panel's model.
const professionalSchema = new Schema<IProfessional>(
  {
    userId: { type: Schema.Types.ObjectId, ref: 'User', index: { unique: true, sparse: true } },
    phone: { type: String },
    name: { type: String, required: true },
    partnerType: {
      type: String,
      enum: ['freelancer', 'service_provider', 'company', 'installation_team'],
      required: true,
    },
    skills: [String],
    experienceYears: { type: Number, default: 0 },
    serviceArea: {
      base: { type: { type: String, enum: ['Point'] }, coordinates: [Number] },
      radiusKm: Number,
      areas: [String],
    },
    availability: {
      online: { type: Boolean, default: false },
      workingDays: [Number],
      hours: { from: String, to: String },
      leaves: [Date],
    },
    kycStatus: {
      type: String,
      enum: ['pending', 'under_review', 'verified', 'rejected'],
      default: 'pending',
      index: true,
    },
    rating: { average: { type: Number, default: 0 }, count: { type: Number, default: 0 } },
  },
  { timestamps: true },
);

professionalSchema.index({ 'serviceArea.base': '2dsphere' });

export const Professional = model<IProfessional>('Professional', professionalSchema);
