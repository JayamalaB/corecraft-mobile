sealed class Failure {
  const Failure({required this.message});

  final String message;

  @override
  String toString() => '$runtimeType(message: $message)';
}

final class NetworkFailure extends Failure {
  const NetworkFailure({required super.message});
}

final class ServerFailure extends Failure {
  const ServerFailure({required super.message, this.statusCode});

  final int? statusCode;
}

final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure({super.message = 'Unauthorized'});
}

final class ValidationFailure extends Failure {
  const ValidationFailure({required super.message, this.errors});

  final Map<String, dynamic>? errors;
}

final class UnexpectedFailure extends Failure {
  const UnexpectedFailure({super.message = 'An unexpected error occurred'});
}
