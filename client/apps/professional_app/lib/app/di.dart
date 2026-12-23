import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../features/jobs/domain/jobs_store.dart';
import '../features/my_profile/my_profile_store.dart';
import '../features/registration/domain/registration_draft.dart';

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
        role: 'professional',
      ),
    )
    ..registerFactory<AuthBloc>(() => AuthBloc(getIt<AuthRepository>()))
    // One draft shared by the 4 registration steps (and the Profile edit screens).
    ..registerLazySingleton<RegistrationDraft>(RegistrationDraft.new)
    // The partner's jobs, shared by Home, Jobs, the job screens and Earnings.
    ..registerLazySingleton<JobsStore>(() => JobsStore(dio: getIt<Dio>()))
    // The logged-in professional from GET /professional/me (real database record).
    ..registerLazySingleton<MyProfileStore>(() => MyProfileStore(getIt<Dio>()));
}