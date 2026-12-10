class AuthUser {
  const AuthUser({
    required this.userId,
    required this.phoneNumber,
    this.name,
  });

  final String userId;
  final String phoneNumber;
  final String? name;
}
