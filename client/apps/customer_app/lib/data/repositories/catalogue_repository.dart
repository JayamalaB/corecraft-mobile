import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:fpdart/fpdart.dart';

import '../models/catalogue_model.dart';

class CatalogueRepository {
  const CatalogueRepository(this._dio);

  final Dio _dio;

  Future<Either<Failure, List<BannerModel>>> getBanners() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/public/banners');
      final list = res.data?['data'] as List<dynamic>? ?? [];
      return Right(list.map((e) => BannerModel.fromJson(e as Map<String, dynamic>)).toList());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, List<CategoryModel>>> getCatalogue() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/public/catalogue');
      final list = res.data?['data'] as List<dynamic>? ?? [];
      return Right(list.map((e) => CategoryModel.fromJson(e as Map<String, dynamic>)).toList());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, List<ServiceModel>>> searchServices(String query) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/public/catalogue/search',
        queryParameters: {'q': query},
      );
      final list = res.data?['data'] as List<dynamic>? ?? [];
      return Right(list.map((e) => ServiceModel.fromJson(e as Map<String, dynamic>)).toList());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, ServiceModel>> getService(String id, {String? city, String? zone}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/public/catalogue/services/$id',
        queryParameters: {
          if (city != null) 'city': city,
          if (zone != null) 'zone': zone,
        },
      );
      final data = res.data?['data'] as Map<String, dynamic>?;
      return Right(ServiceModel.fromJson(data?['service'] as Map<String, dynamic>));
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }

  Future<Either<Failure, List<ServiceAreaModel>>> getServiceAreas() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/public/service-areas');
      final list = res.data?['data'] as List<dynamic>? ?? [];
      return Right(list.map((e) => ServiceAreaModel.fromJson(e as Map<String, dynamic>)).toList());
    } on DioException catch (e) {
      return ApiClient.handleError(e);
    }
  }
}
