import { Schema, model, Document, Types } from 'mongoose';

export type BookingStatus = 'pending' | 'assigned' | 'in_progress' | 'completed' | 'cancelled';

export interface ITimelineEntry {
  status: string;
  note?: string;
  byName?: string;
  at: Date;
}

export interface IBooking extends Document {
  _id: Types.ObjectId;
  code: string;
  customer: Types.ObjectId;
  service: Types.ObjectId;
  professional?: Types.ObjectId;
  addressText?: string;
  city?: string;
  zone?: string;
  scheduledAt: Date;
  status: BookingStatus;
  timeline: ITimelineEntry[];
  customerNote?: string;
  adminNote?: string;
  media: string[];
  basePrice: number;
  visitCharge: number;
  taxAmount: number;
  total: number;
  paymentStatus: 'unpaid' | 'paid' | 'refunded';
  paymentMode?: 'online' | 'offline';
  cancelReason?: string;
  createdAt: Date;
  updatedAt: Date;
}

const timelineSchema = new Schema<ITimelineEntry>(
  {
    status: { type: String, required: true },
    note: String,
    byName: String,
    at: { type: Date, default: Date.now },
  },
  { _id: false },
);

const bookingSchema = new Schema<IBooking>(
  {
    code: { type: String, required: true, unique: true, index: true },
    customer: { type: Schema.Types.ObjectId, ref: 'Customer', required: true, index: true },
    service: { type: Schema.Types.ObjectId, ref: 'Service', required: true },
    professional: { type: Schema.Types.ObjectId, ref: 'Professional' },
    addressText: String,
    city: String,
    zone: String,
    scheduledAt: { type: Date, required: true },
    status: {
      type: String,
      enum: ['pending', 'assigned', 'in_progress', 'completed', 'cancelled'],
      default: 'pending',
      index: true,
    },
    timeline: [timelineSchema],
    customerNote: String,
    adminNote: String,
    media: [String],
    basePrice: { type: Number, default: 0 },
    visitCharge: { type: Number, default: 0 },
    taxAmount: { type: Number, default: 0 },
    total: { type: Number, default: 0 },
    paymentStatus: {
      type: String,
      enum: ['unpaid', 'paid', 'refunded'],
      default: 'unpaid',
    },
    paymentMode: { type: String, enum: ['online', 'offline'] },
    cancelReason: String,
  },
  { timestamps: true },
);

export const Booking = model<IBooking>('Booking', bookingSchema);
