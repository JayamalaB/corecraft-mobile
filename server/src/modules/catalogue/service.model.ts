import { Schema, model, Document, Types } from 'mongoose';

export type BookingMode = 'ADMIN_QUOTE' | 'INSTANT';
export type FieldType = 'text' | 'number' | 'select' | 'boolean' | 'media';

export interface RequirementField {
  key: string;
  label: string;
  type: FieldType;
  options?: string[];
  required: boolean;
}

export interface IService extends Document {
  _id: Types.ObjectId;
  categoryId: Types.ObjectId;
  name: string;
  description: string;
  bookingMode: BookingMode;
  requirementTemplate: RequirementField[];
  active: boolean;
  createdAt: Date;
  updatedAt: Date;
}

const requirementFieldSchema = new Schema<RequirementField>(
  {
    key: { type: String, required: true },
    label: { type: String, required: true },
    type: { type: String, enum: ['text', 'number', 'select', 'boolean', 'media'], required: true },
    options: [String],
    required: { type: Boolean, default: true },
  },
  { _id: false },
);

const serviceSchema = new Schema<IService>(
  {
    categoryId: { type: Schema.Types.ObjectId, ref: 'Category', required: true, index: true },
    name: { type: String, required: true },
    description: { type: String, required: true },
    bookingMode: { type: String, enum: ['ADMIN_QUOTE', 'INSTANT'], default: 'ADMIN_QUOTE' },
    requirementTemplate: [requirementFieldSchema],
    active: { type: Boolean, default: true, index: true },
  },
  { timestamps: true },
);

export const Service = model<IService>('Service', serviceSchema);
