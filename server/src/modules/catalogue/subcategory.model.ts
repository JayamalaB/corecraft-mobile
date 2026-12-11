import { Schema, model, Document, Types } from 'mongoose';

export interface ISubCategory extends Document {
  _id: Types.ObjectId;
  category: Types.ObjectId;
  name: string;
  icon?: string;
  image?: string;
  order: number;
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

const subCategorySchema = new Schema<ISubCategory>(
  {
    category: { type: Schema.Types.ObjectId, ref: 'Category', required: true, index: true },
    name: { type: String, required: true },
    icon: String,
    image: String,
    order: { type: Number, default: 0 },
    isActive: { type: Boolean, default: true, index: true },
  },
  { timestamps: true },
);

export const SubCategory = model<ISubCategory>('SubCategory', subCategorySchema);
