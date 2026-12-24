import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/catalogue_repository.dart';
import '../../../data/repositories/customer_repository.dart';
import '../../../data/repositories/enquiry_repository.dart';
import 'home_state.dart';

class HomeCubit extends Cubit<HomeState> {
  HomeCubit(this._catalogue, this._bookings, this._customer, this._enquiry)
      : super(const HomeInitial());

  final CatalogueRepository _catalogue;
  final BookingRepository _bookings;
  final CustomerRepository _customer;
  final EnquiryRepository _enquiry;

  Future<void> load() async {
    emit(const HomeLoading());

    final bannersRes = await _catalogue.getBanners();
    final catalogueRes = await _catalogue.getCatalogue();
    final profileRes = await _customer.getProfile();
    final bookingsRes = await _bookings.getBookings();
    final enquiriesRes = await _enquiry.getEnquiries();

    if (bannersRes.isLeft() && catalogueRes.isLeft()) {
      emit(HomeError(message: bannersRes.fold((f) => f.message, (_) => 'Failed to load')));
      return;
    }

    final banners = bannersRes.getOrElse((_) => []);
    final categories = catalogueRes.getOrElse((_) => []);
    final profile = profileRes.fold((_) => null, (c) => c);
    final bookingsList = bookingsRes.getOrElse((_) => []);
    final enquiriesList = enquiriesRes.getOrElse((_) => []);

    final activeBooking = bookingsList.where((b) => b.isActive).firstOrNull;
    final activeEnquiry = enquiriesList
        .where((e) => e.status == 'open' || e.status == 'quoted')
        .firstOrNull;

    emit(HomeLoaded(
      banners: banners,
      categories: categories,
      activeBooking: activeBooking,
      activeEnquiry: activeEnquiry,
      customerName: profile?.name,
      defaultAddress: profile?.defaultAddress?.displayText,
    ));
  }
}
