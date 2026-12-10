import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';
import 'package:injectable/injectable.dart';

import '../../domain/entities/auth_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/auth_response_model.dart';

@LazySingleton(as: AuthRepository)
class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._dio, this._storage);

  final Dio _dio;
  final SecureStorageService _storage;

  @override
  Future<Either<Failure, void>> requestOtp(String phoneNumber) async {
    try {
      await _dio.post<void>(
        '/auth/otp/request',
        data: {'phoneNumber': phoneNumber},
      );
      return const Right(null);
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  @override
  Future<Either<Failure, AuthUser>> verifyOtp({
    required String phoneNumber,
    required String otp,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/otp/verify',
        data: {'phoneNumber': phoneNumber, 'otp': otp},
      );
      final model = AuthResponseModel.fromJson(response.data!);
      await _storage.saveAccessToken(model.accessToken);
      await _storage.saveRefreshToken(model.refreshToken);
      return Right(model.toEntity());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  @override
  Future<Either<Failure, void>> logout() async {
    await _storage.clearTokens();
    return const Right(null);
  }

  @override
  Future<Either<Failure, AuthUser?>> getAuthenticatedUser() async {
    final token = await _storage.getAccessToken();
    if (token == null) return const Right(null);
    try {
      final response = await _dio.get<Map<String, dynamic>>('/auth/me');
      final model = AuthResponseModel.fromJson(response.data!);
      return Right(model.toEntity());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }
}
