import { Schema, model, Document, Types } from 'mongoose';

export interface IPrice extends Document {
  _id: Types.ObjectId;
  service: Types.ObjectId;
  city: string;
  zone: string;
  basePrice: number;
  visitCharge: number;
  taxPercent?: number;
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

const priceSchema = new Schema<IPrice>(
  {
    service: { type: Schema.Types.ObjectId, ref: 'Service', required: true, index: true },
    city: { type: String, default: '' },
    zone: { type: String, default: '' },
    basePrice: { type: Number, required: true },
    visitCharge: { type: Number, default: 0 },
    taxPercent: Number,
    isActive: { type: Boolean, default: true, index: true },
  },
  { timestamps: true },
);

priceSchema.index({ service: 1, city: 1, zone: 1 }, { unique: true });

export const Price = model<IPrice>('Price', priceSchema);
