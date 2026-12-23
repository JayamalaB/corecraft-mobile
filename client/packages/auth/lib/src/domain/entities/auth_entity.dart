class AuthUser {
  const AuthUser({
    required this.userId,
    required this.phoneNumber,
    required this.role,
    this.name,
  });

  final String userId;
  final String phoneNumber;

  /// 'customer' or 'professional' — the same phone can have one account per role.
  final String role;
  final String? name;
}
