import { Schema, model, Document, Types } from 'mongoose';

export interface ICustomer extends Document {
  _id: Types.ObjectId;
  userId: Types.ObjectId;
  name: string;
  email?: string;
  createdAt: Date;
  updatedAt: Date;
}

const customerSchema = new Schema<ICustomer>(
  {
    userId: { type: Schema.Types.ObjectId, ref: 'User', required: true, unique: true, index: true },
    name: { type: String, required: true },
    email: { type: String },
  },
  { timestamps: true },
);

export const Customer = model<ICustomer>('Customer', customerSchema);
