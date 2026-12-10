import 'package:core/core.dart';
import 'package:fpdart/fpdart.dart';

import '../entities/auth_entity.dart';

abstract interface class AuthRepository {
  Future<Either<Failure, void>> requestOtp(String phoneNumber);
  Future<Either<Failure, AuthUser>> verifyOtp({
    required String phoneNumber,
    required String otp,
  });
  Future<Either<Failure, void>> logout();
  Future<Either<Failure, AuthUser?>> getAuthenticatedUser();
}
