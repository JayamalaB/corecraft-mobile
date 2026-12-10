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
        if (statusCode == 401) {
          return const UnauthorizedFailure();
        }
        if (statusCode == 422) {
          final errors = e.response?.data is Map<String, dynamic>
              ? e.response!.data as Map<String, dynamic>
              : null;
          return ValidationFailure(
            message: 'Validation failed',
            errors: errors,
          );
        }
        final data = e.response?.data;
        final msg = (data is Map<String, dynamic>) ? data['message']?.toString() : null;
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
