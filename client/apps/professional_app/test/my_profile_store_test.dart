import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/my_profile/my_profile_store.dart';

/// A Dio that answers GET /professional/me with [body] instead of calling a server.
Dio _fakeDio(Map<String, dynamic> body) => Dio()
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(Response(requestOptions: options, data: body)),
    ),
  );

void main() {
  group('MyProfile.fromJson (admin panel record)', () {
    test('reads a record like Murugan S, with rating as { average, count }', () {
      final me = MyProfile.fromJson({
        'name': 'Murugan S',
        'phone': '9710000000',
        'email': 'murugan@example.com',
        'city': 'Pollachi',
        'experienceYears': 2,
        'status': 'active',
        'isAvailable': true,
        'rating': {'average': 4.6, 'count': 12},
      });
      expect(me.name, 'Murugan S');
      expect(me.initials, 'MS');
      expect(me.city, 'Pollachi');
      expect(me.rating, 4.6);
      expect(me.ratingCount, 12);
    });

    test('also accepts rating as a plain number, and missing fields', () {
      final me = MyProfile.fromJson({'name': '  ', 'rating': 4});
      expect(me.name, 'Partner');
      expect(me.rating, 4.0);
      expect(me.ratingCount, isNull);
      expect(me.phone, '');
    });
  });

  group('MyProfileStore', () {
    test('loads the profile from /professional/me', () async {
      final store = MyProfileStore(
        _fakeDio({
          'data': {
            'profile': {'name': 'Murugan S', 'phone': '9710000000'},
            'isRegistered': true,
          },
        }),
      );
      await store.load();
      expect(store.state, MyProfileState.loaded);
      expect(store.profile?.name, 'Murugan S');
    });

    test('a number with no professional record is "not registered"', () async {
      final store = MyProfileStore(
        _fakeDio({
          'data': {'profile': null, 'isRegistered': false},
        }),
      );
      await store.load();
      expect(store.state, MyProfileState.notRegistered);
      expect(store.profile, isNull);

      store.clear();
      expect(store.state, MyProfileState.idle);
    });
  });
}
