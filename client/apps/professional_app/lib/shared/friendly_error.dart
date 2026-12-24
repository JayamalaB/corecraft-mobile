import 'package:dio/dio.dart';

/// Simple text for a failed request (TL team's UI/UX guide: "Clear status messages …
/// in simple language"). Dio's own messages are technical, so they are never shown.

const kNoInternetMessage = 'No internet. Check your connection and try again.';

/// True when the server could not be reached at all (offline, slow or dropped network).
bool isNoInternet(DioException e) =>
    e.response == null &&
    const {
      DioExceptionType.connectionError,
      DioExceptionType.connectionTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.unknown,
    }.contains(e.type);

/// The server's own message ({ "error": { "message": … } }, written for people), the
/// no-internet text, or [fallback].
String friendlyError(DioException e, String fallback) {
  if (isNoInternet(e)) return kNoInternetMessage;
  final body = e.response?.data;
  final errorJson = body is Map ? body['error'] : null;
  final message = errorJson is Map ? errorJson['message'] : null;
  if (message is String && message.trim().isNotEmpty) return message;
  final status = e.response?.statusCode ?? 0;
  if (status >= 500) return 'Something went wrong on our side. Please try again in a moment.';
  return fallback;
}
