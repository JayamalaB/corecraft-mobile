import { Schema, model, Document, Types } from 'mongoose';

export interface IDocument {
  _id: Types.ObjectId;
  docType: 'id_proof' | 'address_proof' | 'skill_certificate' | 'photo' | 'other';
  number?: string;
  fileUrl?: string;
  status: 'pending' | 'approved' | 'rejected';
  rejectReason?: string;
  reviewedAt?: Date;
  reviewedBy?: Types.ObjectId;
}

export interface IProfessional extends Document {
  _id: Types.ObjectId;
  name: string;
  phone: string;
  email?: string;
  city?: string;
  address?: string;
  bio?: string;
  experienceYears: number;
  skills: Types.ObjectId[];
  documents: IDocument[];
  status: 'pending' | 'active' | 'rejected' | 'suspended';
  statusReason?: string;
  isAvailable: boolean;
  workingDays: string[];
  workingFrom: string;
  workingTo: string;
  rating: { avg: number; count: number };
  deviceTokens: string[];
  lastLoginAt?: Date;
  createdAt: Date;
  updatedAt: Date;
}

const docSchema = new Schema<IDocument>(
  {
    docType: {
      type: String,
      enum: ['id_proof', 'address_proof', 'skill_certificate', 'photo', 'other'],
      required: true,
    },
    number: String,
    fileUrl: String,
    status: { type: String, enum: ['pending', 'approved', 'rejected'], default: 'pending' },
    rejectReason: String,
    reviewedAt: Date,
    reviewedBy: { type: Schema.Types.ObjectId, ref: 'Admin' },
  },
  { _id: true },
);

const professionalSchema = new Schema<IProfessional>(
  {
    name: { type: String, required: true },
    phone: { type: String, required: true, unique: true, index: true },
    email: String,
    city: String,
    address: String,
    bio: String,
    experienceYears: { type: Number, default: 0 },
    skills: [{ type: Schema.Types.ObjectId, ref: 'Category' }],
    documents: [docSchema],
    status: {
      type: String,
      enum: ['pending', 'active', 'rejected', 'suspended'],
      default: 'pending',
      index: true,
    },
    statusReason: String,
    isAvailable: { type: Boolean, default: true },
    workingDays: [String],
    workingFrom: { type: String, default: '09:00' },
    workingTo: { type: String, default: '18:00' },
    rating: {
      avg: { type: Number, default: 0 },
      count: { type: Number, default: 0 },
    },
    deviceTokens: [String],
    lastLoginAt: Date,
  },
  { timestamps: true },
);

export const Professional = model<IProfessional>('Professional', professionalSchema);
