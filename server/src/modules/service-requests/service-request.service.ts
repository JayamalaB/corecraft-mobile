import { ServiceRequest } from './service-request.model.js';
import { validateTransition, type RequestStatus } from './state-machine.js';
import { AppError } from '../../shared/errors/AppError.js';
import type { UserRole } from '../users/user.model.js';

let caseCounter = 1000;

export function generateCaseId(): string {
  caseCounter += 1;
  return `CC${caseCounter}`;
}

export async function transition(
  requestId: string,
  toStatus: RequestStatus,
  actorId: string,
  actorRole: UserRole,
): Promise<void> {
  const request = await ServiceRequest.findById(requestId);
  if (!request) throw AppError.notFound('ServiceRequest');

  validateTransition(request.status, toStatus, actorRole);

  request.status = toStatus;
  request.statusHistory.push({ status: toStatus, at: new Date(), by: actorId as never });
  await request.save();
}
