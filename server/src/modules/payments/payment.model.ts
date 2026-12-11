import { Schema, model, Document, Types } from 'mongoose';

export interface IPayment extends Document {
  _id: Types.ObjectId;
  code: string;
  booking?: Types.ObjectId;
  customer?: Types.ObjectId;
  professional?: Types.ObjectId;
  amount: number;
  commissionAmount: number;
  gateway: 'razorpay' | 'upi' | 'card' | 'cash';
  gatewayRef?: string;
  status: 'pending' | 'success' | 'failed' | 'refunded' | 'partially_refunded';
  failureReason?: string;
  refundAmount: number;
  refundReason?: string;
  refundedAt?: Date;
  paidAt?: Date;
  createdAt: Date;
  updatedAt: Date;
}

const paymentSchema = new Schema<IPayment>(
  {
    code: { type: String, required: true, unique: true, index: true },
    booking: { type: Schema.Types.ObjectId, ref: 'Booking' },
    customer: { type: Schema.Types.ObjectId, ref: 'Customer', index: true },
    professional: { type: Schema.Types.ObjectId, ref: 'Professional' },
    amount: { type: Number, required: true },
    commissionAmount: { type: Number, default: 0 },
    gateway: { type: String, enum: ['razorpay', 'upi', 'card', 'cash'], default: 'cash' },
    gatewayRef: String,
    status: {
      type: String,
      enum: ['pending', 'success', 'failed', 'refunded', 'partially_refunded'],
      default: 'pending',
      index: true,
    },
    failureReason: String,
    refundAmount: { type: Number, default: 0 },
    refundReason: String,
    refundedAt: Date,
    paidAt: Date,
  },
  { timestamps: true },
);

export const Payment = model<IPayment>('Payment', paymentSchema);
