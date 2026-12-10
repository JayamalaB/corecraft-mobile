import 'package:core/core.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

import '../entities/auth_entity.dart';
import '../repositories/auth_repository.dart';

@injectable
class VerifyOtpUseCase {
  const VerifyOtpUseCase(this._repository);

  final AuthRepository _repository;

  Future<Either<Failure, AuthUser>> call({
    required String phoneNumber,
    required String otp,
  }) =>
      _repository.verifyOtp(phoneNumber: phoneNumber, otp: otp);
}
