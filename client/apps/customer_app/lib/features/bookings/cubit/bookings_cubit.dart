import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/booking_model.dart';
import '../../../data/models/enquiry_model.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/enquiry_repository.dart';
import 'bookings_state.dart';

class BookingsCubit extends Cubit<BookingsState> {
  BookingsCubit(this._bookingRepo, this._enquiryRepo) : super(const BookingsInitial());

  final BookingRepository _bookingRepo;
  final EnquiryRepository _enquiryRepo;
  List<BookingModel> _all = [];
  List<EnquiryModel> _enquiries = [];

  Future<void> load() async {
    emit(const BookingsLoading());
    final bookingResult = await _bookingRepo.getBookings();
    bookingResult.fold(
      (f) { emit(BookingsError(message: f.message)); return; },
      (list) => _all = list,
    );
    if (state is BookingsError) return;
    final enquiryResult = await _enquiryRepo.getEnquiries();
    enquiryResult.fold(
      (_) => _enquiries = [],
      (list) => _enquiries = list,
    );
    _emitSplit();
  }

  void _emitSplit() {
    emit(BookingsLoaded(
      active: _all.where((b) => b.isActive).toList(),
      completed: _all.where((b) => b.isCompleted).toList(),
      cancelled: _all.where((b) => b.isCancelled).toList(),
      enquiries: _enquiries,
    ));
  }
}
