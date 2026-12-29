import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../data/repositories/booking_repository.dart';
import '../data/repositories/catalogue_repository.dart';
import '../data/repositories/customer_repository.dart';
import '../data/repositories/enquiry_repository.dart';
import '../features/bookings/cubit/bookings_cubit.dart';
import '../features/home/cubit/home_cubit.dart';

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
      ),
    )
    ..registerLazySingleton<CatalogueRepository>(
      () => CatalogueRepository(getIt<Dio>()),
    )
    ..registerLazySingleton<BookingRepository>(
      () => BookingRepository(getIt<Dio>()),
    )
    ..registerLazySingleton<CustomerRepository>(
      () => CustomerRepository(getIt<Dio>()),
    )
    ..registerLazySingleton<EnquiryRepository>(
      () => EnquiryRepository(getIt<Dio>()),
    )
    ..registerFactory<AuthBloc>(() => AuthBloc(getIt<AuthRepository>()))
    ..registerFactory<HomeCubit>(
      () => HomeCubit(
        getIt<CatalogueRepository>(),
        getIt<BookingRepository>(),
        getIt<CustomerRepository>(),
        getIt<EnquiryRepository>(),
      ),
    )
    ..registerFactory<BookingsCubit>(
      () => BookingsCubit(getIt<BookingRepository>(), getIt<EnquiryRepository>()),
    );
}
