import '../../../data/models/booking_model.dart';
import '../../../data/models/catalogue_model.dart' show BannerModel, CategoryModel;
import '../../../data/models/enquiry_model.dart';

sealed class HomeState {
  const HomeState();
}

final class HomeInitial extends HomeState {
  const HomeInitial();
}

final class HomeLoading extends HomeState {
  const HomeLoading();
}

final class HomeLoaded extends HomeState {
  const HomeLoaded({
    required this.banners,
    required this.categories,
    this.activeBooking,
    this.activeEnquiry,
    this.customerName,
    this.defaultAddress,
  });

  final List<BannerModel> banners;
  final List<CategoryModel> categories;
  final BookingModel? activeBooking;
  final EnquiryModel? activeEnquiry;
  final String? customerName;
  final String? defaultAddress;
}

final class HomeError extends HomeState {
  const HomeError({required this.message});

  final String message;
}
