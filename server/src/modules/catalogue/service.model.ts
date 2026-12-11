import { Schema, model, Document, Types } from 'mongoose';

export interface IService extends Document {
  _id: Types.ObjectId;
  category: Types.ObjectId;
  subCategory?: Types.ObjectId;
  name: string;
  description?: string;
  icon?: string;
  image?: string;
  bookingType: 'direct' | 'enquiry';
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

const serviceSchema = new Schema<IService>(
  {
    category: { type: Schema.Types.ObjectId, ref: 'Category', required: true, index: true },
    subCategory: { type: Schema.Types.ObjectId, ref: 'SubCategory' },
    name: { type: String, required: true },
    description: String,
    icon: String,
    image: String,
    bookingType: { type: String, enum: ['direct', 'enquiry'], default: 'direct', index: true },
    isActive: { type: Boolean, default: true, index: true },
  },
  { timestamps: true },
);

serviceSchema.index({ name: 'text', description: 'text' });

export const Service = model<IService>('Service', serviceSchema);
