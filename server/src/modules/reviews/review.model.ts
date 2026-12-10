import { Schema, model, Document, Types } from 'mongoose';

export interface IReview extends Document {
  _id: Types.ObjectId;
  requestId: Types.ObjectId;
  customerId: Types.ObjectId;
  professionalId: Types.ObjectId;
  rating: number;
  tags: string[];
  comment?: string;
  createdAt: Date;
  updatedAt: Date;
}

const reviewSchema = new Schema<IReview>(
  {
    requestId: { type: Schema.Types.ObjectId, ref: 'ServiceRequest', required: true, unique: true },
    customerId: { type: Schema.Types.ObjectId, ref: 'Customer', required: true, index: true },
    professionalId: { type: Schema.Types.ObjectId, ref: 'Professional', required: true, index: true },
    rating: { type: Number, min: 1, max: 5, required: true },
    tags: [String],
    comment: String,
  },
  { timestamps: true },
);

export const Review = model<IReview>('Review', reviewSchema);
