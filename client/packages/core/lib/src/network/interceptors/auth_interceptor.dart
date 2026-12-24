import 'package:core/src/storage/secure_storage_service.dart';
import 'package:dio/dio.dart';

// No refresh-token flow — backend issues 8h access tokens only.
// On 401, clear stored token and let the app redirect to login.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required Dio dio, required SecureStorageService storage})
      : _storage = storage;

  final SecureStorageService _storage;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _storage.getAccessToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (err.response?.statusCode == 401) {
      await _storage.clearTokens();
    }
    handler.next(err);
  }
}
