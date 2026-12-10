import '../../domain/entities/auth_entity.dart';

class AuthResponseModel {
  const AuthResponseModel({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.phoneNumber,
    this.name,
  });

  final String accessToken;
  final String refreshToken;
  final String userId;
  final String phoneNumber;
  final String? name;

  factory AuthResponseModel.fromJson(Map<String, dynamic> json) =>
      AuthResponseModel(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        userId: json['userId'] as String,
        phoneNumber: json['phoneNumber'] as String,
        name: json['name'] as String?,
      );

  AuthUser toEntity() => AuthUser(
        userId: userId,
        phoneNumber: phoneNumber,
        name: name,
      );
}
