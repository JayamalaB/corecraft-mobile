import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';
import 'package:image_picker/image_picker.dart';

import '../models/booking_model.dart';

class BookingRepository {
  const BookingRepository(this._dio);

  final Dio _dio;

  Future<Either<Failure, List<BookingModel>>> getBookings({String? status}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/customer/bookings',
        queryParameters: {if (status != null) 'status': status},
      );
      final list = res.data?['data'] as List<dynamic>? ?? [];
      return Right(list.map((e) => BookingModel.fromJson(e as Map<String, dynamic>)).toList());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, BookingModel>> getBooking(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/customer/bookings/$id');
      return Right(BookingModel.fromJson(res.data?['data'] as Map<String, dynamic>));
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, BookingModel>> createBooking({
    required String serviceId,
    required String scheduledAt,
    required String addressText,
    required String city,
    String zone = '',
    String? customerNote,
    String paymentMode = 'offline',
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/customer/bookings',
        data: {
          'serviceId': serviceId,
          'scheduledAt': scheduledAt,
          'addressText': addressText,
          'city': city,
          'zone': zone,
          if (customerNote != null) 'customerNote': customerNote,
          'paymentMode': paymentMode,
        },
      );
      return Right(BookingModel.fromJson(res.data?['data'] as Map<String, dynamic>));
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, BookingModel>> cancelBooking(String id, String reason) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/customer/bookings/$id/cancel',
        data: {'reason': reason},
      );
      return Right(BookingModel.fromJson(res.data?['data'] as Map<String, dynamic>));
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, List<String>>> uploadMedia(String bookingId, XFile file) async {
    try {
      final bytes = await file.readAsBytes();
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: file.name),
      });
      final res = await _dio.post<Map<String, dynamic>>(
        '/customer/bookings/$bookingId/media',
        data: formData,
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      return Right((data['media'] as List<dynamic>? ?? []).cast<String>());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, List<String>>> removeMedia(String bookingId, String url) async {
    try {
      final res = await _dio.delete<Map<String, dynamic>>(
        '/customer/bookings/$bookingId/media',
        data: {'url': url},
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      return Right((data['media'] as List<dynamic>? ?? []).cast<String>());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, void>> submitReview({
    required String bookingId,
    required int rating,
    List<String> tags = const [],
    String? comment,
  }) async {
    try {
      await _dio.post<void>(
        '/customer/bookings/$bookingId/review',
        data: {'rating': rating, 'tags': tags, if (comment != null) 'comment': comment},
      );
      return const Right(null);
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }
}
