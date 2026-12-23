import '../../domain/entities/auth_entity.dart';

/// The `user` object the server returns from /auth/otp/verify and /auth/me:
/// {"id": "...", "phone": "+91...", "role": "professional"}
class AuthUserModel {
  const AuthUserModel({
    required this.id,
    required this.phone,
    required this.role,
  });

  final String id;
  final String phone;
  final String role;

  factory AuthUserModel.fromJson(Map<String, dynamic> json) => AuthUserModel(
        id: json['id'] as String,
        phone: json['phone'] as String,
        role: json['role'] as String,
      );

  AuthUser toEntity() => AuthUser(userId: id, phoneNumber: phone, role: role);
}

/// The `data` object returned by POST /auth/otp/verify:
/// {"accessToken": "...", "refreshToken": "...", "isNewUser": true, "user": {...}}
class AuthResponseModel {
  const AuthResponseModel({
    required this.accessToken,
    required this.refreshToken,
    required this.isNewUser,
    required this.user,
  });

  final String accessToken;
  final String refreshToken;
  final bool isNewUser;
  final AuthUserModel user;

  factory AuthResponseModel.fromJson(Map<String, dynamic> json) =>
      AuthResponseModel(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        isNewUser: json['isNewUser'] as bool? ?? false,
        user: AuthUserModel.fromJson(json['user'] as Map<String, dynamic>),
      );

  AuthUser toEntity() => user.toEntity();
}
