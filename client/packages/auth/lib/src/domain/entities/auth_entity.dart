class AuthUser {
  const AuthUser({
    required this.userId,
    required this.phoneNumber,
    this.name,
    this.email,
    this.isNewCustomer = false,
  });

  final String userId;
  final String phoneNumber;
  final String? name;
  final String? email;
  final bool isNewCustomer;
}
