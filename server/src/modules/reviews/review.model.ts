import { Schema, model, Document, Types } from 'mongoose';

export interface IReview extends Document {
  _id: Types.ObjectId;
  booking: Types.ObjectId;
  customer: Types.ObjectId;
  professional: Types.ObjectId;
  rating: number;
  tags: string[];
  comment?: string;
  status: 'visible' | 'hidden';
  hideReason?: string;
  createdAt: Date;
  updatedAt: Date;
}

const reviewSchema = new Schema<IReview>(
  {
    booking: { type: Schema.Types.ObjectId, ref: 'Booking', required: true, unique: true },
    customer: { type: Schema.Types.ObjectId, ref: 'Customer', required: true, index: true },
    professional: { type: Schema.Types.ObjectId, ref: 'Professional', required: true, index: true },
    rating: { type: Number, required: true, min: 1, max: 5 },
    tags: [String],
    comment: String,
    status: { type: String, enum: ['visible', 'hidden'], default: 'visible', index: true },
    hideReason: String,
  },
  { timestamps: true },
);

export const Review = model<IReview>('Review', reviewSchema);
