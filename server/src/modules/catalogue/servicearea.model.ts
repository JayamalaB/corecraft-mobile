import { Schema, model, Document, Types } from 'mongoose';

export interface IZone {
  _id: Types.ObjectId;
  name: string;
  pincodes: string[];
}

export interface IServiceArea extends Document {
  _id: Types.ObjectId;
  city: string;
  state: string;
  zones: IZone[];
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

const zoneSchema = new Schema<IZone>(
  {
    name: { type: String, required: true },
    pincodes: [String],
  },
  { _id: true },
);

const serviceAreaSchema = new Schema<IServiceArea>(
  {
    city: { type: String, required: true, unique: true, index: true },
    state: { type: String, default: 'Tamil Nadu' },
    zones: [zoneSchema],
    isActive: { type: Boolean, default: true, index: true },
  },
  { timestamps: true },
);

export const ServiceArea = model<IServiceArea>('ServiceArea', serviceAreaSchema);
