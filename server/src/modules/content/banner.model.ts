import { Schema, model, Document, Types } from 'mongoose';

export interface IBanner extends Document {
  _id: Types.ObjectId;
  title?: string;
  imageUrl: string;
  link?: string;
  order: number;
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

const bannerSchema = new Schema<IBanner>(
  {
    title: String,
    imageUrl: { type: String, required: true },
    link: String,
    order: { type: Number, default: 0, index: true },
    isActive: { type: Boolean, default: true, index: true },
  },
  { timestamps: true },
);

export const Banner = model<IBanner>('Banner', bannerSchema);
