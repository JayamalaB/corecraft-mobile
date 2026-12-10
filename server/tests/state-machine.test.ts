import { describe, it, expect } from 'vitest';
import { validateTransition, getAllowedTransitions, type RequestStatus } from '../src/modules/service-requests/state-machine.js';
import { AppError } from '../src/shared/errors/AppError.js';

describe('Service Request State Machine', () => {
  it('admin can move REQUESTED → UNDER_REVIEW', () => {
    expect(() => validateTransition('REQUESTED', 'UNDER_REVIEW', 'admin')).not.toThrow();
  });

  it('customer cannot move REQUESTED → UNDER_REVIEW', () => {
    expect(() => validateTransition('REQUESTED', 'UNDER_REVIEW', 'customer')).toThrow(AppError);
  });

  it('professional cannot move REQUESTED → UNDER_REVIEW', () => {
    expect(() => validateTransition('REQUESTED', 'UNDER_REVIEW', 'professional')).toThrow(AppError);
  });

  it('customer can approve a sent quotation', () => {
    expect(() => validateTransition('QUOTATION_SENT', 'QUOTATION_APPROVED', 'customer')).not.toThrow();
  });

  it('customer can request revision on a sent quotation', () => {
    expect(() =>
      validateTransition('QUOTATION_SENT', 'QUOTATION_REVISION_REQUESTED', 'customer'),
    ).not.toThrow();
  });

  it('professional can accept an assigned job', () => {
    expect(() => validateTransition('PROFESSIONAL_ASSIGNED', 'ACCEPTED', 'professional')).not.toThrow();
  });

  it('professional drives the job to COMPLETED', () => {
    const steps: Array<[RequestStatus, RequestStatus]> = [
      ['ACCEPTED', 'ON_THE_WAY'],
      ['ON_THE_WAY', 'IN_PROGRESS'],
      ['IN_PROGRESS', 'COMPLETED'],
    ];
    for (const [from, to] of steps) {
      expect(() => validateTransition(from, to, 'professional')).not.toThrow();
    }
  });

  it('throws INVALID_TRANSITION for impossible transition', () => {
    expect(() => validateTransition('REQUESTED', 'COMPLETED', 'admin')).toThrow(AppError);
    try {
      validateTransition('REQUESTED', 'COMPLETED', 'admin');
    } catch (e) {
      expect((e as AppError).code).toBe('INVALID_TRANSITION');
    }
  });

  it('getAllowedTransitions returns correct next states for admin from UNDER_REVIEW', () => {
    const allowed = getAllowedTransitions('UNDER_REVIEW', 'admin');
    expect(allowed).toContain('CONFIRMED_WITH_CUSTOMER');
    expect(allowed).toContain('CANCELLED');
  });

  it('customer cannot cancel an IN_PROGRESS job', () => {
    expect(() => validateTransition('IN_PROGRESS', 'CANCELLED', 'customer')).toThrow(AppError);
  });

  it('admin can cancel even after PROFESSIONAL_ASSIGNED', () => {
    expect(() =>
      validateTransition('PROFESSIONAL_ASSIGNED', 'CANCELLED', 'admin'),
    ).not.toThrow();
  });
});
