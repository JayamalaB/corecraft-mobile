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
  userId: Types.ObjectId;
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

const professionalSchema = new Schema<IProfessional>(
  {
    userId: { type: Schema.Types.ObjectId, ref: 'User', required: true, unique: true, index: true },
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
