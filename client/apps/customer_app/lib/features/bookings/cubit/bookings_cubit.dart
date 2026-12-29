import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/booking_model.dart';
import '../../../data/repositories/booking_repository.dart';
import 'bookings_state.dart';

class BookingsCubit extends Cubit<BookingsState> {
  BookingsCubit(this._repository) : super(const BookingsInitial());

  final BookingRepository _repository;
  List<BookingModel> _all = [];

  Future<void> load() async {
    emit(const BookingsLoading());
    final result = await _repository.getBookings();
    result.fold(
      (f) => emit(BookingsError(message: f.message)),
      (list) {
        _all = list;
        _emitSplit();
      },
    );
  }

  void _emitSplit() {
    emit(BookingsLoaded(
      active: _all.where((b) => b.isActive).toList(),
      completed: _all.where((b) => b.isCompleted).toList(),
      cancelled: _all.where((b) => b.isCancelled).toList(),
    ));
  }
}
