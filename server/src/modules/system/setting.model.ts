import { Schema, model, Document } from 'mongoose';

export interface ISetting extends Document {
  key: string;
  value: Record<string, unknown>;
  updatedAt: Date;
}

const settingSchema = new Schema<ISetting>(
  {
    key: { type: String, required: true, unique: true, index: true },
    value: { type: Schema.Types.Mixed, required: true },
  },
  { timestamps: { createdAt: false, updatedAt: true } },
);

export const Setting = model<ISetting>('Setting', settingSchema);

// Helpers to read typed setting groups
export async function getSetting<T>(key: string, defaults: T): Promise<T> {
  const doc = await Setting.findOne({ key }).lean();
  if (!doc) return defaults;
  return { ...defaults, ...(doc.value as Partial<T>) };
}
