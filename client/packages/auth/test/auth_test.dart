import 'package:auth/auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeIndianPhone', () {
    test('turns common ways of typing a number into +91XXXXXXXXXX', () {
      const expected = '+919876543210';
      for (final typed in [
        '9876543210',
        '98765 43210',
        '09876543210',
        '919876543210',
        '+91 98765 43210',
        '+91-98765-43210',
      ]) {
        expect(AuthRepositoryImpl.normalizeIndianPhone(typed), expected, reason: typed);
      }
    });

    test('leaves numbers it does not recognise for the server to reject', () {
      expect(AuthRepositoryImpl.normalizeIndianPhone(' 12345 '), '12345');
    });
  });

  group('AuthResponseModel.fromJson', () {
    test('reads the data object of POST /auth/otp/verify', () {
      final model = AuthResponseModel.fromJson({
        'accessToken': 'access',
        'refreshToken': 'refresh',
        'isNewUser': true,
        'user': {'id': 'u1', 'phone': '+919876543210', 'role': 'professional'},
      });

      expect(model.accessToken, 'access');
      expect(model.refreshToken, 'refresh');
      expect(model.isNewUser, isTrue);

      final user = model.toEntity();
      expect(user.userId, 'u1');
      expect(user.phoneNumber, '+919876543210');
      expect(user.role, 'professional');
    });
  });
}
