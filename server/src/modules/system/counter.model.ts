import { Schema, model } from 'mongoose';

export interface ICounter {
  _id: string;
  seq: number;
}

const counterSchema = new Schema<ICounter>(
  {
    _id: { type: String, required: true },
    seq: { type: Number, default: 0 },
  },
  { timestamps: false },
);

export const Counter = model<ICounter>('Counter', counterSchema);

export async function nextCode(prefix: string): Promise<string> {
  const counter = await Counter.findByIdAndUpdate(
    prefix,
    { $inc: { seq: 1 } },
    { new: true, upsert: true },
  );
  return `${prefix}-${String(counter!.seq).padStart(5, '0')}`;
}
