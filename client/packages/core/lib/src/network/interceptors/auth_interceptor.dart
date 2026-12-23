import 'package:core/src/storage/secure_storage_service.dart';
import 'package:dio/dio.dart';

class AuthInterceptor extends Interceptor {
  AuthInterceptor({required Dio dio, required SecureStorageService storage})
      : _dio = dio,
        _storage = storage;

  final Dio _dio;
  final SecureStorageService _storage;
  bool _isRefreshing = false;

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
    // Login calls (/auth/...) answer 401 for a wrong OTP or a dead refresh token:
    // refreshing would not help there, so only other requests trigger a refresh.
    final isAuthCall = err.requestOptions.path.startsWith('/auth/');
    if (err.response?.statusCode == 401 && !_isRefreshing && !isAuthCall) {
      _isRefreshing = true;
      try {
        final refreshToken = await _storage.getRefreshToken();
        if (refreshToken != null) {
          final response = await _dio.post<Map<String, dynamic>>(
            '/auth/refresh',
            data: {'refreshToken': refreshToken},
          );
          // The server answers {"data": {"accessToken": ..., "refreshToken": ...}}.
          final tokens = response.data?['data'] as Map<String, dynamic>?;
          final newToken = tokens?['accessToken'] as String?;
          final newRefreshToken = tokens?['refreshToken'] as String?;
          if (newToken != null && newRefreshToken != null) {
            await _storage.saveAccessToken(newToken);
            // The old refresh token is now revoked, so the new one must be kept.
            await _storage.saveRefreshToken(newRefreshToken);
            err.requestOptions.headers['Authorization'] = 'Bearer $newToken';
            final retryResponse = await _dio.fetch<dynamic>(err.requestOptions);
            handler.resolve(retryResponse);
            return;
          }
        }
      } catch (_) {
        await _storage.clearTokens();
        // TODO: broadcast logout event (e.g. via a stream in a SessionManager)
      } finally {
        _isRefreshing = false;
      }
    }
    handler.next(err);
  }
}
