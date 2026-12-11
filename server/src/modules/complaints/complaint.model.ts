import { Schema, model, Document, Types } from 'mongoose';

export interface IComplaintNote {
  text: string;
  internal: boolean;
  byName?: string;
  at: Date;
}

export interface IComplaint extends Document {
  _id: Types.ObjectId;
  code: string;
  customer: Types.ObjectId;
  booking?: Types.ObjectId;
  professional?: Types.ObjectId;
  subject: string;
  description?: string;
  category: 'service_quality' | 'payment' | 'behaviour' | 'delay' | 'other';
  priority: 'low' | 'medium' | 'high';
  status: 'open' | 'in_progress' | 'resolved' | 'closed';
  assignedTo?: Types.ObjectId;
  resolution?: string;
  notes: IComplaintNote[];
  createdAt: Date;
  updatedAt: Date;
}

const noteSchema = new Schema<IComplaintNote>(
  {
    text: { type: String, required: true },
    internal: { type: Boolean, default: false },
    byName: String,
    at: { type: Date, default: Date.now },
  },
  { _id: false },
);

const complaintSchema = new Schema<IComplaint>(
  {
    code: { type: String, required: true, unique: true, index: true },
    customer: { type: Schema.Types.ObjectId, ref: 'Customer', required: true, index: true },
    booking: { type: Schema.Types.ObjectId, ref: 'Booking' },
    professional: { type: Schema.Types.ObjectId, ref: 'Professional' },
    subject: { type: String, required: true },
    description: String,
    category: {
      type: String,
      enum: ['service_quality', 'payment', 'behaviour', 'delay', 'other'],
      default: 'other',
    },
    priority: { type: String, enum: ['low', 'medium', 'high'], default: 'medium' },
    status: {
      type: String,
      enum: ['open', 'in_progress', 'resolved', 'closed'],
      default: 'open',
      index: true,
    },
    assignedTo: { type: Schema.Types.ObjectId, ref: 'Admin' },
    resolution: String,
    notes: [noteSchema],
  },
  { timestamps: true },
);

export const Complaint = model<IComplaint>('Complaint', complaintSchema);
