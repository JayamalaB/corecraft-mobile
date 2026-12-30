import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';
import 'package:image_picker/image_picker.dart';

import '../models/enquiry_model.dart';

class EnquiryRepository {
  const EnquiryRepository(this._dio);

  final Dio _dio;

  Future<Either<Failure, List<EnquiryModel>>> getEnquiries() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/customer/enquiries');
      final list = res.data?['data'] as List<dynamic>? ?? [];
      return Right(list.map((e) => EnquiryModel.fromJson(e as Map<String, dynamic>)).toList());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, EnquiryModel>> getEnquiry(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/customer/enquiries/$id');
      return Right(EnquiryModel.fromJson(res.data?['data'] as Map<String, dynamic>));
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, EnquiryModel>> createEnquiry({
    required String serviceId,
    String? title,
    String? description,
    String? propertyType,
    String? scheduledAt,
    String? timeSlot,
    String? addressText,
    String? city,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/customer/enquiries',
        data: {
          'serviceId': serviceId,
          if (title != null) 'title': title,
          if (description != null) 'description': description,
          if (propertyType != null) 'propertyType': propertyType,
          if (scheduledAt != null) 'scheduledAt': scheduledAt,
          if (timeSlot != null) 'timeSlot': timeSlot,
          if (addressText != null) 'addressText': addressText,
          if (city != null) 'city': city,
        },
      );
      return Right(EnquiryModel.fromJson(res.data?['data'] as Map<String, dynamic>));
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, List<String>>> uploadMedia(String enquiryId, XFile file) async {
    try {
      final bytes = await file.readAsBytes();
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: file.name),
      });
      final res = await _dio.post<Map<String, dynamic>>(
        '/customer/enquiries/$enquiryId/media',
        data: formData,
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      return Right((data['media'] as List<dynamic>? ?? []).cast<String>());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, List<String>>> removeMedia(String enquiryId, String url) async {
    try {
      final res = await _dio.delete<Map<String, dynamic>>(
        '/customer/enquiries/$enquiryId/media',
        data: {'url': url},
      );
      final data = res.data?['data'] as Map<String, dynamic>? ?? {};
      return Right((data['media'] as List<dynamic>? ?? []).cast<String>());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, void>> respondToQuote({
    required String enquiryId,
    required String quoteId,
    required String action, // approve | reject | request_changes
    String? note,
  }) async {
    try {
      await _dio.post<void>(
        '/customer/enquiries/$enquiryId/quotes/$quoteId/respond',
        data: {'action': action, if (note != null) 'note': note},
      );
      return const Right(null);
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }
}
