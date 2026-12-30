import { Types } from 'mongoose';
import { AppError } from '../../shared/errors/AppError.js';
import { logger } from '../../shared/utils/logger.js';
import { Professional } from './professional.model.js';
import { companyScope, maskNumber } from './professional.service.js';
import type { JoinDocType } from './registration.service.js';

// A partner's own ID documents, inside the existing `documents` list of their
// `professionals` record. Admin panel shape: { docType, number, fileUrl, status, _id }.
// Rules (admin guide + panel note "Changed documents need approval again"):
// - only the partner's own record, in their own company;
// - a new document, or a new file on a document, is always status "pending";
// - only these fields are written (plus the record's updatedAt) — no new fields.

type Doc = Record<string, unknown> & { _id: Types.ObjectId };
type StoredDocument = Record<string, unknown> & { _id?: Types.ObjectId; docType?: unknown };

export interface AppDocument {
  docType: string;
  number: unknown;
  status: string;
  fileUrl?: string;
}

const collection = () => Professional.db.collection('professionals');

function documentsOf(pro: Doc): StoredDocument[] {
  return Array.isArray(pro.documents) ? (pro.documents as StoredDocument[]) : [];
}

/** Adds a new document (type + number) waiting for approval. One of each type. */
export async function addDocument(pro: Doc, docType: JoinDocType, number: string): Promise<AppDocument> {
  if (documentsOf(pro).some((d) => d.docType === docType)) {
    throw AppError.conflict('You have already added this document. Add a photo to it instead.');
  }
  const document = { docType, number: number.trim(), status: 'pending', _id: new Types.ObjectId() };
  const result = await collection().updateOne(
    // The type check again inside the update, so two quick taps can't add it twice.
    { _id: pro._id, ...companyScope(pro), 'documents.docType': { $ne: docType } },
    { $push: { documents: document }, $set: { updatedAt: new Date() } } as Record<string, unknown>,
  );
  if (result.matchedCount === 0) throw AppError.conflict('You have already added this document. Add a photo to it instead.');
  logger.info({ professional: String(pro._id), docType }, 'Partner added a document');
  return { docType, number: maskNumber(document.number), status: 'pending' };
}

/**
 * Puts the uploaded file's full link on the partner's document; it needs approval again.
 * The admin's old rejectReason is cleared (it was about the old file); reviewedAt/reviewedBy
 * stay as the admin panel's history.
 */
export async function attachDocumentFile(pro: Doc, docType: string, fileUrl: string): Promise<AppDocument> {
  const existing = documentsOf(pro).find((d) => d.docType === docType);
  if (!existing) throw AppError.notFound('Document');
  // Match the exact list entry by its _id (admin records have one); else by type.
  const which = existing._id ? { 'documents._id': existing._id } : { 'documents.docType': docType };
  const result = await collection().updateOne(
    { _id: pro._id, ...companyScope(pro), ...which },
    {
      $set: { 'documents.$.fileUrl': fileUrl, 'documents.$.status': 'pending', updatedAt: new Date() },
      $unset: { 'documents.$.rejectReason': '' },
    },
  );
  if (result.matchedCount === 0) throw AppError.notFound('Document');
  logger.info({ professional: String(pro._id), docType }, 'Partner uploaded a document file');
  return { docType, number: maskNumber(existing.number), status: 'pending', fileUrl };
}
