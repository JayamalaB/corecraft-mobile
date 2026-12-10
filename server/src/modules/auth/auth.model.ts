import { Schema, model, Document, Types } from 'mongoose';

export interface IOtpRecord extends Document {
  _id: Types.ObjectId;
  phone: string;
  role: string;
  otpHash: string;
  expiresAt: Date;
  attempts: number;
  createdAt: Date;
}

const otpSchema = new Schema<IOtpRecord>(
  {
    phone: { type: String, required: true, index: true },
    role: { type: String, required: true },
    otpHash: { type: String, required: true },
    expiresAt: { type: Date, required: true },
    attempts: { type: Number, default: 0 },
  },
  { timestamps: { createdAt: true, updatedAt: false } },
);

otpSchema.index({ phone: 1, role: 1, createdAt: 1 });
otpSchema.index({ expiresAt: 1 }, { expireAfterSeconds: 0 });

export const OtpRecord = model<IOtpRecord>('OtpRecord', otpSchema);
