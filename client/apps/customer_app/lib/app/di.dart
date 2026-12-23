import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

final GetIt getIt = GetIt.instance;

Future<void> configureDependencies(AppConfig config) async {
  if (getIt.isRegistered<AppConfig>()) return;

  getIt
    ..registerSingleton<AppConfig>(config)
    ..registerLazySingleton<SecureStorageService>(
      () => const SecureStorageService(),
    )
    ..registerLazySingleton<Dio>(
      () => ApiClient.create(
        getIt<AppConfig>(),
        getIt<SecureStorageService>(),
      ),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(
        getIt<Dio>(),
        getIt<SecureStorageService>(),
        role: 'customer',
      ),
    )
    ..registerFactory<AuthBloc>(() => AuthBloc(getIt<AuthRepository>()));
}