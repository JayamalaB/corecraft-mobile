import { Schema, model, Document, Types } from 'mongoose';

export type ComplaintStatus = 'OPEN' | 'IN_REVIEW' | 'RESOLVED' | 'CLOSED';

export interface IComplaint extends Document {
  _id: Types.ObjectId;
  requestId: Types.ObjectId;
  raisedBy: Types.ObjectId;
  description: string;
  status: ComplaintStatus;
  createdAt: Date;
  updatedAt: Date;
}

const complaintSchema = new Schema<IComplaint>(
  {
    requestId: { type: Schema.Types.ObjectId, ref: 'ServiceRequest', required: true, index: true },
    raisedBy: { type: Schema.Types.ObjectId, ref: 'User', required: true },
    description: { type: String, required: true },
    status: {
      type: String,
      enum: ['OPEN', 'IN_REVIEW', 'RESOLVED', 'CLOSED'],
      default: 'OPEN',
      index: true,
    },
  },
  { timestamps: true },
);

export const Complaint = model<IComplaint>('Complaint', complaintSchema);
