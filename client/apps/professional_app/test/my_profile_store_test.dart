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
  availabilityTests();
  ratingsAndAvailabilityTests();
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

    test('reads working days, hours, skills and documents', () {
      final me = MyProfile.fromJson({
        'name': 'Murugan S',
        'workingDays': ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
        'workingFrom': '09:00',
        'workingTo': '18:00',
        'skills': ['AC repair', {'name': 'Plumbing'}, '6b238271b7ce49322f0e1a66'],
        'documents': [<String, dynamic>{}, <String, dynamic>{}],
        'address': '',
      });
      expect(me.workingSummary, 'Mon, Tue, Wed, Thu, Fri, Sat · 09:00 – 18:00');
      expect(me.skills, ['AC repair', 'Plumbing']);
      expect(me.skillIdCount, 1);
      expect(me.documentCount, 2);
      expect(me.address, isNull); // empty text counts as "not set"
    });

    test('real admin shape: rating { avg, count } and skill ids named by the server', () {
      final me = MyProfile.fromJson({
        'name': 'Murugan S',
        'rating': {'avg': 4.6, 'count': 12},
        'skills': ['6b238271b7ce49322f0e1a66', '6b238271b7ce49322f0e1a67'],
        'skillNames': ['CCTV installation', 'Security'],
      });
      expect(me.rating, 4.6);
      expect(me.ratingCount, 12);
      expect(me.skills, ['CCTV installation', 'Security']);
      expect(me.skillIdCount, 0);
    });

    test('working days stored as numbers or full names', () {
      expect(MyProfile.fromJson({'workingDays': [1, 2, 0]}).workingDays, ['Mon', 'Tue', 'Sun']);
      expect(MyProfile.fromJson({'workingDays': ['monday', 'FRIDAY']}).workingDays, ['Mon', 'Fri']);
      expect(MyProfile.fromJson({}).workingSummary, isNull);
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

/// Answers GET /professional/me with Murugan, and PUT /professional/availability as asked.
Dio _availabilityDio({bool fail = false, List<Object?>? sent}) => Dio()
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if (options.method == 'PUT') {
          sent?.add(options.data);
          if (fail) {
            return handler.reject(
              DioException(requestOptions: options, type: DioExceptionType.connectionError),
            );
          }
          return handler.resolve(Response(requestOptions: options, data: {'data': options.data}));
        }
        return handler.resolve(
          Response(
            requestOptions: options,
            data: {
              'data': {
                'profile': {'name': 'Murugan S', 'isAvailable': true},
              },
            },
          ),
        );
      },
    ),
  );

void availabilityTests() {
  group('Online / Offline switch', () {
    test('saves isAvailable and keeps the new value', () async {
      final sent = <Object?>[];
      final store = MyProfileStore(_availabilityDio(sent: sent));
      await store.load();
      expect(store.profile!.isAvailable, isTrue);

      expect(await store.setAvailable(false), isNull);
      expect(sent, [
        {'isAvailable': false},
      ]);
      expect(store.profile!.isAvailable, isFalse);
      expect(store.profile!.name, 'Murugan S'); // everything else kept
      expect(store.savingAvailability, isFalse);
    });

    test('moves back and returns a message when saving fails', () async {
      final store = MyProfileStore(_availabilityDio(fail: true));
      await store.load();
      final error = await store.setAvailable(false);
      expect(error, isNotNull);
      expect(store.profile!.isAvailable, isTrue);
    });
  });
}

void ratingsAndAvailabilityTests() {
  group('Reviews and working hours (real data)', () {
    test('reviews from /profile/ratings are loaded with the profile', () async {
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) => handler.resolve(
              Response(
                requestOptions: options,
                data: options.path.endsWith('/ratings')
                    ? {
                        'data': {
                          'average': 4.7,
                          'count': 3,
                          'starCounts': [2, 1, 0, 0, 0],
                          'reviews': [
                            {'rating': 5, 'comment': 'Neat work', 'customerName': 'Arun Textiles', 'service': 'CCTV installation'},
                          ],
                        },
                      }
                    : {
                        'data': {
                          'profile': {'name': 'Murugan S'},
                        },
                      },
              ),
            ),
          ),
        );
      final store = MyProfileStore(dio);
      await store.load();
      expect(store.ratings!.starCounts, [2, 1, 0, 0, 0]);
      expect(store.ratings!.reviews.single.customer, 'Arun Textiles');
      expect(store.ratings!.reviews.single.stars, 5);
    });

    test('saveAvailability sends days and hours in the admin panel format', () async {
      final sent = <Object?>[];
      final store = MyProfileStore(_availabilityDio(sent: sent));
      final error = await store.saveAvailability(
        isAvailable: true,
        workingDays: ['Mon', 'Wed'],
        workingFrom: '08:30',
        workingTo: '20:00',
      );
      expect(error, isNull);
      expect(sent.single, {'isAvailable': true, 'workingDays': ['Mon', 'Wed'], 'workingFrom': '08:30', 'workingTo': '20:00'});
      expect(store.state, MyProfileState.loaded); // reloaded after saving
    });
  });
}
