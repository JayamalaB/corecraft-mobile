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
        '/auth/otp/send',
        data: {'phone': phoneNumber},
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
        data: {'phone': phoneNumber, 'otp': otp},
      );
      final model = AuthResponseModel.fromJson(response.data!);
      await _storage.saveAccessToken(model.accessToken);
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
      final response = await _dio.get<Map<String, dynamic>>('/customer/me');
      final data = response.data?['data'] as Map<String, dynamic>?;
      if (data == null) return const Right(null);
      return Right(AuthUser(
        userId: data['_id'] as String,
        phoneNumber: data['phone'] as String,
        name: data['name'] as String?,
        email: data['email'] as String?,
      ));
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _storage.clearTokens();
        return const Right(null);
      }
      return ApiClient.handleError(e);
    }
  }
}
