sealed class AuthEvent {
  const AuthEvent();
}

final class AuthRequestOtp extends AuthEvent {
  const AuthRequestOtp({required this.phoneNumber});

  final String phoneNumber;
}

final class AuthVerifyOtp extends AuthEvent {
  const AuthVerifyOtp({required this.phoneNumber, required this.otp});

  final String phoneNumber;
  final String otp;
}

final class AuthLogout extends AuthEvent {
  const AuthLogout();
}

final class AuthCheckStatus extends AuthEvent {
  const AuthCheckStatus();
}
