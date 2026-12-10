import { AppError } from '../../shared/errors/AppError.js';
import type { UserRole } from '../users/user.model.js';

export type RequestStatus =
  | 'REQUESTED'
  | 'UNDER_REVIEW'
  | 'CONFIRMED_WITH_CUSTOMER'
  | 'QUOTATION_SENT'
  | 'QUOTATION_REVISION_REQUESTED'
  | 'QUOTATION_APPROVED'
  | 'QUOTATION_REJECTED'
  | 'PROFESSIONAL_ASSIGNED'
  | 'ACCEPTED'
  | 'ON_THE_WAY'
  | 'IN_PROGRESS'
  | 'COMPLETED'
  | 'CANCELLED';

type ActorRole = UserRole | 'system';

interface TransitionRule {
  from: RequestStatus[];
  to: RequestStatus;
  allowedRoles: ActorRole[];
}

// Single source of truth for all allowed status transitions.
const TRANSITIONS: TransitionRule[] = [
  // Admin review flow
  { from: ['REQUESTED'], to: 'UNDER_REVIEW', allowedRoles: ['admin'] },
  { from: ['UNDER_REVIEW'], to: 'CONFIRMED_WITH_CUSTOMER', allowedRoles: ['admin'] },
  { from: ['CONFIRMED_WITH_CUSTOMER'], to: 'QUOTATION_SENT', allowedRoles: ['admin'] },

  // Customer responds to quotation
  { from: ['QUOTATION_SENT', 'QUOTATION_REVISION_REQUESTED'], to: 'QUOTATION_APPROVED', allowedRoles: ['customer'] },
  { from: ['QUOTATION_SENT', 'QUOTATION_APPROVED'], to: 'QUOTATION_REVISION_REQUESTED', allowedRoles: ['customer'] },
  { from: ['QUOTATION_SENT', 'QUOTATION_REVISION_REQUESTED'], to: 'QUOTATION_REJECTED', allowedRoles: ['customer'] },

  // Admin can re-send after revision
  { from: ['QUOTATION_REVISION_REQUESTED'], to: 'QUOTATION_SENT', allowedRoles: ['admin'] },

  // Admin assigns professional after approval
  { from: ['QUOTATION_APPROVED'], to: 'PROFESSIONAL_ASSIGNED', allowedRoles: ['admin'] },

  // Professional accepts job
  { from: ['PROFESSIONAL_ASSIGNED'], to: 'ACCEPTED', allowedRoles: ['professional'] },

  // Professional updates job progress
  { from: ['ACCEPTED'], to: 'ON_THE_WAY', allowedRoles: ['professional'] },
  { from: ['ON_THE_WAY'], to: 'IN_PROGRESS', allowedRoles: ['professional'] },
  { from: ['IN_PROGRESS'], to: 'COMPLETED', allowedRoles: ['professional'] },

  // Cancellation — admin can cancel from most states, customer can cancel before assignment
  {
    from: [
      'REQUESTED', 'UNDER_REVIEW', 'CONFIRMED_WITH_CUSTOMER',
      'QUOTATION_SENT', 'QUOTATION_REVISION_REQUESTED', 'QUOTATION_APPROVED',
      'PROFESSIONAL_ASSIGNED', 'ACCEPTED',
    ],
    to: 'CANCELLED',
    allowedRoles: ['admin'],
  },
  {
    from: ['REQUESTED', 'UNDER_REVIEW', 'CONFIRMED_WITH_CUSTOMER', 'QUOTATION_SENT', 'QUOTATION_REVISION_REQUESTED'],
    to: 'CANCELLED',
    allowedRoles: ['customer'],
  },
];

export function validateTransition(
  from: RequestStatus,
  to: RequestStatus,
  actorRole: ActorRole,
): void {
  const rule = TRANSITIONS.find(
    (t) => t.to === to && t.from.includes(from) && t.allowedRoles.includes(actorRole),
  );
  if (!rule) {
    throw AppError.invalidTransition(from, to);
  }
}

export function getAllowedTransitions(from: RequestStatus, actorRole: ActorRole): RequestStatus[] {
  return TRANSITIONS.filter((t) => t.from.includes(from) && t.allowedRoles.includes(actorRole)).map(
    (t) => t.to,
  );
}
