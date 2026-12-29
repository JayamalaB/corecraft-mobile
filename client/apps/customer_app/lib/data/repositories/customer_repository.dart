import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';

import '../models/customer_model.dart';

class CustomerRepository {
  const CustomerRepository(this._dio);

  final Dio _dio;

  Future<Either<Failure, CustomerModel>> getProfile() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/customer/me');
      return Right(CustomerModel.fromJson(res.data?['data'] as Map<String, dynamic>));
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, CustomerModel>> updateProfile({String? name, String? email}) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        '/customer/me',
        data: {
          if (name != null) 'name': name,
          if (email != null) 'email': email,
        },
      );
      return Right(CustomerModel.fromJson(res.data?['data'] as Map<String, dynamic>));
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, List<AddressModel>>> getAddresses() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/customer/me/addresses');
      final list = res.data?['data'] as List<dynamic>? ?? [];
      return Right(list.map((e) => AddressModel.fromJson(e as Map<String, dynamic>)).toList());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, AddressModel>> addAddress(AddressModel address) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/customer/me/addresses',
        data: address.toJson(),
      );
      return Right(AddressModel.fromJson(res.data?['data'] as Map<String, dynamic>));
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, void>> deleteAddress(String addressId) async {
    try {
      await _dio.delete<void>('/customer/me/addresses/$addressId');
      return const Right(null);
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, List<Map<String, dynamic>>>> getComplaints() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/customer/complaints');
      final list = res.data?['data'] as List<dynamic>? ?? [];
      return Right(list.cast<Map<String, dynamic>>());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, void>> submitComplaint({
    required String subject,
    String? bookingId,
    String? description,
    String category = 'other',
  }) async {
    try {
      await _dio.post<void>(
        '/customer/complaints',
        data: {
          'subject': subject,
          if (bookingId != null) 'bookingId': bookingId,
          if (description != null) 'description': description,
          'category': category,
        },
      );
      return const Right(null);
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }
}
