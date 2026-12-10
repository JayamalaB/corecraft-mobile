import { Schema, model, Document, Types } from 'mongoose';

export type QuotationStatus =
  | 'SENT'
  | 'APPROVED'
  | 'REJECTED'
  | 'REVISION_REQUESTED'
  | 'EXPIRED';

export interface QuotationItem {
  description: string;
  qty: number;
  unitPrice: number;
}

export interface IQuotation extends Document {
  _id: Types.ObjectId;
  requestId: Types.ObjectId;
  version: number;
  items: QuotationItem[];
  visitCharge: number;
  discount: number;
  taxPercent: number;
  total: number;
  validUntil: Date;
  status: QuotationStatus;
  customerRemarks?: string;
  createdBy: Types.ObjectId;
  createdAt: Date;
  updatedAt: Date;
}

const quotationSchema = new Schema<IQuotation>(
  {
    requestId: { type: Schema.Types.ObjectId, ref: 'ServiceRequest', required: true, index: true },
    version: { type: Number, required: true, default: 1 },
    items: [
      {
        description: String,
        qty: Number,
        unitPrice: Number,
        _id: false,
      },
    ],
    visitCharge: { type: Number, default: 0 },
    discount: { type: Number, default: 0 },
    taxPercent: { type: Number, default: 18 },
    total: { type: Number, required: true },
    validUntil: { type: Date, required: true },
    status: {
      type: String,
      enum: ['SENT', 'APPROVED', 'REJECTED', 'REVISION_REQUESTED', 'EXPIRED'],
      default: 'SENT',
      index: true,
    },
    customerRemarks: String,
    createdBy: { type: Schema.Types.ObjectId, ref: 'User', required: true },
  },
  { timestamps: true },
);

export const Quotation = model<IQuotation>('Quotation', quotationSchema);
