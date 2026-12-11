import { Schema, model, Document, Types } from 'mongoose';

export interface IAddress {
  _id: Types.ObjectId;
  label: 'Home' | 'Work' | 'Shop' | 'Office' | 'Other';
  line1: string;
  landmark?: string;
  area?: string;
  city?: string;
  pincode?: string;
  isDefault: boolean;
}

export interface ICustomer extends Document {
  _id: Types.ObjectId;
  name: string;
  phone: string;
  email?: string;
  addresses: IAddress[];
  status: 'active' | 'blocked';
  blockReason?: string;
  blockedAt?: Date;
  blockedBy?: Types.ObjectId;
  // Mobile app additions
  otpCode?: string;
  otpExpiry?: Date;
  lastLoginAt?: Date;
  deviceTokens: string[];
  createdAt: Date;
  updatedAt: Date;
}

const addressSchema = new Schema<IAddress>(
  {
    label: { type: String, enum: ['Home', 'Work', 'Shop', 'Office', 'Other'], default: 'Home' },
    line1: { type: String, required: true },
    landmark: String,
    area: String,
    city: String,
    pincode: String,
    isDefault: { type: Boolean, default: false },
  },
  { _id: true },
);

const customerSchema = new Schema<ICustomer>(
  {
    name: { type: String, required: true },
    phone: { type: String, required: true, unique: true, index: true },
    email: { type: String, lowercase: true },
    addresses: [addressSchema],
    status: { type: String, enum: ['active', 'blocked'], default: 'active', index: true },
    blockReason: String,
    blockedAt: Date,
    blockedBy: { type: Schema.Types.ObjectId, ref: 'Admin' },
    otpCode: String,
    otpExpiry: Date,
    lastLoginAt: Date,
    deviceTokens: [String],
  },
  { timestamps: true },
);

customerSchema.index({ name: 'text', email: 'text' });

export const Customer = model<ICustomer>('Customer', customerSchema);
