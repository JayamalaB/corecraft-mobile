import 'package:core/core.dart';
import 'package:fpdart/fpdart.dart';

import '../entities/auth_entity.dart';

abstract interface class AuthRepository {
  /// Sends an OTP. Returns the code itself only when the server runs in
  /// dev OTP mode (local testing); otherwise null.
  Future<Either<Failure, String?>> requestOtp(String phoneNumber);
  Future<Either<Failure, AuthUser>> verifyOtp({
    required String phoneNumber,
    required String otp,
  });
  Future<Either<Failure, void>> logout();
  Future<Either<Failure, AuthUser?>> getAuthenticatedUser();
}
