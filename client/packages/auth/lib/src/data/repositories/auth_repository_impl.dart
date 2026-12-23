import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';

import '../../domain/entities/auth_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/auth_response_model.dart';

/// Talks to the server's /auth endpoints.
///
/// [role] is 'customer' in the customer app and 'professional' in the partner app:
/// the server keeps a separate account per role for the same phone number.
class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._dio, this._storage, {required this.role});

  final Dio _dio;
  final SecureStorageService _storage;
  final String role;

  /// Turns what the user typed into the server's format: +91 followed by 10 digits.
  /// "98765 43210", "09876543210", "919876543210" and "+91 98765 43210" all
  /// become "+919876543210". Anything else is sent as typed and the server rejects it.
  static String normalizeIndianPhone(String input) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 10) return '+91$digits';
    if (digits.length == 11 && digits.startsWith('0')) return '+91${digits.substring(1)}';
    if (digits.length == 12 && digits.startsWith('91')) return '+$digits';
    return input.trim();
  }

  @override
  Future<Either<Failure, String?>> requestOtp(String phoneNumber) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/otp/send',
        data: {'phone': normalizeIndianPhone(phoneNumber), 'role': role},
      );
      // Present only when the server runs with DEV_OTP_MODE=true.
      return Right(response.data?['devOtp'] as String?);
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
        data: {
          'phone': normalizeIndianPhone(phoneNumber),
          'otp': otp.trim(),
          'role': role,
        },
      );
      final model = AuthResponseModel.fromJson(
        response.data!['data'] as Map<String, dynamic>,
      );
      await _storage.saveAccessToken(model.accessToken);
      await _storage.saveRefreshToken(model.refreshToken);
      return Right(model.toEntity());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  @override
  Future<Either<Failure, void>> logout() async {
    // Tell the server to revoke this device's refresh token. If that fails
    // (e.g. offline) we still log out locally; the token expires on its own.
    final refreshToken = await _storage.getRefreshToken();
    if (refreshToken != null) {
      try {
        await _dio.post<void>('/auth/logout', data: {'refreshToken': refreshToken});
      } on DioException catch (_) {}
    }
    await _storage.clearTokens();
    return const Right(null);
  }

  @override
  Future<Either<Failure, AuthUser?>> getAuthenticatedUser() async {
    final token = await _storage.getAccessToken();
    if (token == null) return const Right(null);
    try {
      final response = await _dio.get<Map<String, dynamic>>('/auth/me');
      final data = response.data!['data'] as Map<String, dynamic>;
      final user = AuthUserModel.fromJson(data['user'] as Map<String, dynamic>);
      return Right(user.toEntity());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }
}
