import 'package:core/src/config/app_config.dart';
import 'package:core/src/errors/failure.dart';
import 'package:core/src/network/interceptors/auth_interceptor.dart';
import 'package:core/src/network/interceptors/logging_interceptor.dart';
import 'package:core/src/storage/secure_storage_service.dart';
import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';

class ApiClient {
  ApiClient._();

  static Dio create(AppConfig config, SecureStorageService storage) {
    final dio = Dio(
      BaseOptions(
        baseUrl: config.apiBaseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    if (config.enableLogging) {
      dio.interceptors.add(LoggingInterceptor());
    }
    dio.interceptors.add(AuthInterceptor(dio: dio, storage: storage));

    return dio;
  }

  static Failure mapDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return const NetworkFailure(message: 'No internet connection or server unreachable.');
      case DioExceptionType.badResponse:
        final statusCode = e.response?.statusCode;
        // The server sends errors as {"error": {"code": ..., "message": ..., "details": ...}}.
        final data = e.response?.data;
        final error = (data is Map<String, dynamic> && data['error'] is Map<String, dynamic>)
            ? data['error'] as Map<String, dynamic>
            : null;
        final code = error?['code']?.toString();
        final msg = error?['message']?.toString();

        // INVALID_OTP is also a 401, but it is a wrong code, not an expired session.
        if (statusCode == 401 && code != 'INVALID_OTP') {
          return UnauthorizedFailure(message: msg ?? 'Unauthorized');
        }
        if (code == 'VALIDATION_ERROR' || statusCode == 422) {
          final details = error?['details'];
          return ValidationFailure(
            message: msg ?? 'Validation failed',
            errors: details is Map<String, dynamic> ? details : null,
          );
        }
        return ServerFailure(
          message: msg ?? 'Server error',
          statusCode: statusCode,
        );
      case DioExceptionType.cancel:
        return const UnexpectedFailure(message: 'Request cancelled');
      case DioExceptionType.unknown:
      case DioExceptionType.badCertificate:
        return const NetworkFailure(message: 'Network error');
    }
  }

  static Either<Failure, T> handleError<T>(DioException e) =>
      Left(mapDioException(e));
}
