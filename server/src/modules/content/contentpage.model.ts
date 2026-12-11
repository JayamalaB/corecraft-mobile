import { Schema, model, Document, Types } from 'mongoose';

export type ContentPageKey = 'terms' | 'privacy' | 'cancellation_policy' | 'refund_policy' | 'about';

export interface IContentPage extends Document {
  _id: Types.ObjectId;
  key: ContentPageKey;
  title: string;
  body: string;
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

const contentPageSchema = new Schema<IContentPage>(
  {
    key: {
      type: String,
      enum: ['terms', 'privacy', 'cancellation_policy', 'refund_policy', 'about'],
      required: true,
      unique: true,
    },
    title: { type: String, required: true },
    body: { type: String, required: true },
    isActive: { type: Boolean, default: true },
  },
  { timestamps: true },
);

export const ContentPage = model<IContentPage>('ContentPage', contentPageSchema);
