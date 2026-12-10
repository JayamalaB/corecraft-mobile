import 'package:core/src/config/app_config.dart';
import 'package:core/src/network/api_client.dart';
import 'package:core/src/storage/secure_storage_service.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';

@module
abstract class CoreModule {
  @lazySingleton
  Dio dio(AppConfig config, SecureStorageService storage) =>
      ApiClient.create(config, storage);
}
