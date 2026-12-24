import '../../domain/entities/auth_entity.dart';

class AuthResponseModel {
  const AuthResponseModel({
    required this.accessToken,
    required this.userId,
    required this.phone,
    this.name,
    this.email,
    this.isNewCustomer = false,
  });

  final String accessToken;
  final String userId;
  final String phone;
  final String? name;
  final String? email;
  final bool isNewCustomer;

  factory AuthResponseModel.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'] as Map<String, dynamic>;
    return AuthResponseModel(
      accessToken: json['accessToken'] as String,
      userId: customer['_id'] as String,
      phone: customer['phone'] as String,
      name: customer['name'] as String?,
      email: customer['email'] as String?,
      isNewCustomer: json['isNewCustomer'] as bool? ?? false,
    );
  }

  AuthUser toEntity() => AuthUser(
        userId: userId,
        phoneNumber: phone,
        name: name,
        email: email,
        isNewCustomer: isNewCustomer,
      );
}
