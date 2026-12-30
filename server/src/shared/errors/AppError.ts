export type ErrorCode =
  | 'VALIDATION_ERROR'
  | 'UNAUTHORIZED'
  | 'FORBIDDEN'
  | 'NOT_FOUND'
  | 'CONFLICT'
  | 'TOO_MANY_REQUESTS'
  | 'INVALID_OTP'
  | 'OTP_EXPIRED'
  | 'INVALID_TRANSITION'
  | 'NOT_IMPLEMENTED'
  | 'JOIN_CLOSED'
  | 'FILE_TOO_LARGE'
  | 'FILES_OFF'
  | 'INTERNAL_ERROR';

export class AppError extends Error {
  constructor(
    public readonly statusCode: number,
    public readonly code: ErrorCode,
    message: string,
    public readonly details?: unknown,
  ) {
    super(message);
    this.name = 'AppError';
    Object.setPrototypeOf(this, AppError.prototype);
  }

  static badRequest(message: string, details?: unknown) {
    return new AppError(400, 'VALIDATION_ERROR', message, details);
  }
  static unauthorized(message = 'Unauthorized') {
    return new AppError(401, 'UNAUTHORIZED', message);
  }
  static forbidden(message = 'Forbidden') {
    return new AppError(403, 'FORBIDDEN', message);
  }
  static notFound(resource = 'Resource') {
    return new AppError(404, 'NOT_FOUND', `${resource} not found`);
  }
  static conflict(message: string) {
    return new AppError(409, 'CONFLICT', message);
  }
  static tooManyRequests(message = 'Too many requests') {
    return new AppError(429, 'TOO_MANY_REQUESTS', message);
  }
  static notImplemented() {
    return new AppError(501, 'NOT_IMPLEMENTED', 'This endpoint is not yet implemented');
  }
  static invalidTransition(from: string, to: string) {
    return new AppError(
      422,
      'INVALID_TRANSITION',
      `Transition from ${from} to ${to} is not allowed`,
    );
  }
}
