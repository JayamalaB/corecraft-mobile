import { Schema, model, Document, Types } from 'mongoose';
import type { RequestStatus } from './state-machine.js';

export interface RequirementValue {
  key: string;
  label: string;
  value: string | number | boolean;
}

export interface ConfirmationInfo {
  confirmedBy: Types.ObjectId;
  confirmedAt: Date;
  channel: 'CALL' | 'WHATSAPP' | 'CHAT';
  notes?: string;
}

export interface StatusHistoryEntry {
  status: RequestStatus;
  at: Date;
  by: Types.ObjectId;
}

export interface IServiceRequest extends Document {
  _id: Types.ObjectId;
  caseId: string;
  customerId: Types.ObjectId;
  serviceId: Types.ObjectId;
  addressId: Types.ObjectId;
  requirements: RequirementValue[];
  media: string[];
  preferredSlot?: { date: Date; period: 'MORNING' | 'AFTERNOON' | 'EVENING' };
  status: RequestStatus;
  confirmation?: ConfirmationInfo;
  professionalId?: Types.ObjectId;
  statusHistory: StatusHistoryEntry[];
  createdAt: Date;
  updatedAt: Date;
}

const serviceRequestSchema = new Schema<IServiceRequest>(
  {
    caseId: { type: String, required: true, unique: true, index: true },
    customerId: { type: Schema.Types.ObjectId, ref: 'Customer', required: true, index: true },
    serviceId: { type: Schema.Types.ObjectId, ref: 'Service', required: true },
    addressId: { type: Schema.Types.ObjectId, ref: 'Address', required: true },
    requirements: [
      {
        key: String,
        label: String,
        value: Schema.Types.Mixed,
        _id: false,
      },
    ],
    media: [String],
    preferredSlot: {
      date: Date,
      period: { type: String, enum: ['MORNING', 'AFTERNOON', 'EVENING'] },
    },
    status: {
      type: String,
      enum: [
        'REQUESTED', 'UNDER_REVIEW', 'CONFIRMED_WITH_CUSTOMER',
        'QUOTATION_SENT', 'QUOTATION_REVISION_REQUESTED', 'QUOTATION_APPROVED',
        'QUOTATION_REJECTED', 'PROFESSIONAL_ASSIGNED', 'ACCEPTED',
        'ON_THE_WAY', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED',
      ],
      default: 'REQUESTED',
      index: true,
    },
    confirmation: {
      confirmedBy: { type: Schema.Types.ObjectId, ref: 'User' },
      confirmedAt: Date,
      channel: { type: String, enum: ['CALL', 'WHATSAPP', 'CHAT'] },
      notes: String,
    },
    professionalId: { type: Schema.Types.ObjectId, ref: 'Professional', index: true },
    statusHistory: [
      {
        status: String,
        at: { type: Date, default: () => new Date() },
        by: { type: Schema.Types.ObjectId, ref: 'User' },
        _id: false,
      },
    ],
  },
  { timestamps: true },
);

export const ServiceRequest = model<IServiceRequest>('ServiceRequest', serviceRequestSchema);
