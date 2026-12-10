import { Schema, model, Document, Types } from 'mongoose';

export interface IAddress extends Document {
  _id: Types.ObjectId;
  ownerId: Types.ObjectId;
  label: string;
  line1: string;
  landmark?: string;
  city: string;
  pincode: string;
  location: { type: 'Point'; coordinates: [number, number] };
  createdAt: Date;
  updatedAt: Date;
}

const addressSchema = new Schema<IAddress>(
  {
    ownerId: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    label: { type: String, required: true },
    line1: { type: String, required: true },
    landmark: String,
    city: { type: String, required: true },
    pincode: { type: String, required: true },
    location: {
      type: { type: String, enum: ['Point'], required: true },
      coordinates: { type: [Number], required: true },
    },
  },
  { timestamps: true },
);

addressSchema.index({ location: '2dsphere' });

export const Address = model<IAddress>('Address', addressSchema);
