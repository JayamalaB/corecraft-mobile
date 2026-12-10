import { Schema, model, Document, Types } from 'mongoose';

export type PaymentStatus = 'PENDING' | 'CAPTURED' | 'FAILED' | 'REFUNDED';

export interface IPayment extends Document {
  _id: Types.ObjectId;
  requestId: Types.ObjectId;
  quotationId: Types.ObjectId;
  amount: number;
  method?: string;
  status: PaymentStatus;
  gatewayRefs: Record<string, string>;
  commissionAmount?: number;
  payoutAmount?: number; // V2 payouts
  createdAt: Date;
  updatedAt: Date;
}

const paymentSchema = new Schema<IPayment>(
  {
    requestId: { type: Schema.Types.ObjectId, ref: 'ServiceRequest', required: true, index: true },
    quotationId: { type: Schema.Types.ObjectId, ref: 'Quotation', required: true },
    amount: { type: Number, required: true },
    method: String,
    status: {
      type: String,
      enum: ['PENDING', 'CAPTURED', 'FAILED', 'REFUNDED'],
      default: 'PENDING',
      index: true,
    },
    gatewayRefs: { type: Map, of: String, default: {} },
    commissionAmount: Number,
    payoutAmount: Number,
  },
  { timestamps: true },
);

export const Payment = model<IPayment>('Payment', paymentSchema);
