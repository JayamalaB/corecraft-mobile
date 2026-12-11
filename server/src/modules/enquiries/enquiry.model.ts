import { Schema, model, Document, Types } from 'mongoose';

export type QuoteCustomerStatus = 'pending' | 'approved' | 'rejected' | 'revision_requested';

export interface ILineItem {
  name: string;
  qty: number;
  unitPrice: number;
  total: number;
}

export interface IQuote {
  _id: Types.ObjectId;
  professional: Types.ObjectId;
  amount: number;
  lineItems: ILineItem[];
  version: number;
  validTill?: Date;
  discount: number;
  teamNote?: string;
  message?: string;
  etaDays?: number;
  customerStatus: QuoteCustomerStatus;
  flagged: boolean;
  flagReason?: string;
  createdAt: Date;
}

export interface IEnquiry extends Document {
  _id: Types.ObjectId;
  code: string;
  customer: Types.ObjectId;
  service: Types.ObjectId;
  title: string;
  description?: string;
  propertyType?: string;
  scheduledAt?: Date;
  timeSlot?: 'morning' | 'afternoon' | 'evening';
  addressText?: string;
  city?: string;
  media: string[];
  status: 'open' | 'quoted' | 'accepted' | 'closed';
  quotes: IQuote[];
  adminNote?: string;
  closeReason?: string;
  createdAt: Date;
  updatedAt: Date;
}

const lineItemSchema = new Schema<ILineItem>(
  {
    name: { type: String, required: true },
    qty: { type: Number, required: true, min: 1 },
    unitPrice: { type: Number, required: true },
    total: { type: Number, required: true },
  },
  { _id: false },
);

const quoteSchema = new Schema<IQuote>(
  {
    professional: { type: Schema.Types.ObjectId, ref: 'Professional', required: true },
    amount: { type: Number, required: true },
    lineItems: [lineItemSchema],
    version: { type: Number, default: 1 },
    validTill: Date,
    discount: { type: Number, default: 0 },
    teamNote: String,
    message: String,
    etaDays: Number,
    customerStatus: {
      type: String,
      enum: ['pending', 'approved', 'rejected', 'revision_requested'],
      default: 'pending',
    },
    flagged: { type: Boolean, default: false },
    flagReason: String,
    createdAt: { type: Date, default: Date.now },
  },
  { _id: true },
);

const enquirySchema = new Schema<IEnquiry>(
  {
    code: { type: String, required: true, unique: true, index: true },
    customer: { type: Schema.Types.ObjectId, ref: 'Customer', required: true, index: true },
    service: { type: Schema.Types.ObjectId, ref: 'Service', required: true },
    title: { type: String, required: true },
    description: String,
    propertyType: String,
    scheduledAt: Date,
    timeSlot: { type: String, enum: ['morning', 'afternoon', 'evening'] },
    addressText: String,
    city: String,
    media: [String],
    status: {
      type: String,
      enum: ['open', 'quoted', 'accepted', 'closed'],
      default: 'open',
      index: true,
    },
    quotes: [quoteSchema],
    adminNote: String,
    closeReason: String,
  },
  { timestamps: true },
);

export const Enquiry = model<IEnquiry>('Enquiry', enquirySchema);
