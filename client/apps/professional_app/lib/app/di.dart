import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../features/app_status/app_status.dart';
import '../features/enquiries/enquiries_store.dart';
import '../features/jobs/domain/jobs_store.dart';
import '../features/my_profile/my_profile_store.dart';
import '../features/profile_edit/profile_request.dart';
import '../features/registration/domain/registration_draft.dart';
import '../shared/offline_cache.dart';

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
      )
        // Keeps the last answers of the main screens for when the phone is offline.
        ..interceptors.add(OfflineCache()),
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
    ..registerLazySingleton<MyProfileStore>(() => MyProfileStore(getIt<Dio>()))
    // Customer enquiries the partner may quote for (GET /professional/enquiries).
    ..registerLazySingleton<EnquiriesStore>(() => EnquiriesStore(getIt<Dio>()))
    // Profile/skill changes waiting for the CoreCraft team's approval (/professional/profile-request).
    ..registerLazySingleton<ProfileRequestStore>(() => ProfileRequestStore(getIt<Dio>()))
    // CoreCraft support phone / WhatsApp from the admin panel (settings.app), for Help.
    ..registerLazySingleton<SupportInfo>(() => SupportInfo(getIt<Dio>()));
}