import '../../../data/models/booking_model.dart';

sealed class BookingsState {
  const BookingsState();
}

final class BookingsInitial extends BookingsState {
  const BookingsInitial();
}

final class BookingsLoading extends BookingsState {
  const BookingsLoading();
}

final class BookingsLoaded extends BookingsState {
  const BookingsLoaded({
    required this.active,
    required this.completed,
    required this.cancelled,
  });

  final List<BookingModel> active;
  final List<BookingModel> completed;
  final List<BookingModel> cancelled;
}

final class BookingsError extends BookingsState {
  const BookingsError({required this.message});

  final String message;
}
