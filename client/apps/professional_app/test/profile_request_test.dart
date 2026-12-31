import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/app/di.dart';
import 'package:professional_app/features/my_profile/my_profile_store.dart';
import 'package:professional_app/features/profile_edit/edit_profile_screen.dart';
import 'package:professional_app/features/profile_edit/profile_request.dart';

const _cctv = 'aaaaaaaaaaaaaaaaaaaaaaaa';
const _network = 'bbbbbbbbbbbbbbbbbbbbbbbb';
const _electrical = 'cccccccccccccccccccccccc';

final _me = MyProfile.fromJson({
  'name': 'Murugan S',
  'phone': '9710000000',
  'email': 'murugan@example.com',
  'city': 'Pollachi',
  'experienceYears': 2,
  'skills': [_cctv, _network],
});

Map<String, dynamic> _pending() => {
      'id': 't1',
      'status': 'pending',
      'createdAt': '2026-12-31T05:00:00.000Z',
      'changes': [
        {'field': 'email', 'label': 'Email', 'from': 'murugan@example.com', 'to': 'murugan.s@gmail.com'},
        {'field': 'skills', 'label': 'Skills', 'from': 'CCTV, Network', 'to': 'CCTV, Electrical'},
      ],
    };

/// A Dio that answers the profile-request calls like the server.
Dio _server({required List<RequestOptions> seen, Map<String, dynamic>? latest, int postStatus = 201}) => Dio()
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        seen.add(options);
        if (options.method == 'POST' && postStatus != 201) {
          handler.reject(
            DioException(
              requestOptions: options,
              type: DioExceptionType.badResponse,
              response: Response(
                requestOptions: options,
                statusCode: postStatus,
                data: {
                  'error': {'code': 'CONFLICT', 'message': 'You already have a change request waiting for the CoreCraft team.'},
                },
              ),
            ),
          );
          return;
        }
        final request = switch (options.method) {
          'POST' => _pending(),
          'DELETE' => {..._pending(), 'status': 'cancelled'},
          _ => latest,
        };
        handler.resolve(
          Response(requestOptions: options, data: {
            'data': {'enabled': true, 'request': request},
          }),
        );
      },
    ),
  );

void main() {
  test('only real changes are sent (same city in other case, same skills in other order = no change)', () {
    Map<String, Object> changes({
      String name = 'Murugan S',
      String email = 'murugan@example.com',
      String? city = 'pollachi',
      int years = 2,
      Set<String> skills = const {_network, _cctv},
    }) =>
        profileChanges(
          me: _me,
          name: name,
          email: email,
          city: city,
          experienceYears: years,
          address: '',
          bio: '',
          skillIds: skills,
        );

    expect(_me.skillIds, [_cctv, _network]);
    expect(changes(), isEmpty);
    expect(changes(email: 'MURUGAN@example.com '), isEmpty);
    expect(
      changes(email: 'murugan.s@gmail.com', years: 3, skills: {_cctv, _electrical}, city: 'Coimbatore'),
      {'email': 'murugan.s@gmail.com', 'city': 'Coimbatore', 'experienceYears': 3, 'skills': [_cctv, _electrical]},
    );
    expect(changes(name: ' Murugan Selvam '), {'name': 'Murugan Selvam'});
  });

  test('the reject reason always ends with a full stop', () {
    expect(withFullStop('please send your full name as on Aadhaar'), 'please send your full name as on Aadhaar.');
    expect(withFullStop('Photo is blurry.'), 'Photo is blurry.');
    expect(withFullStop('Wrong city?'), 'Wrong city?');
  });

  test('a request from the server: changes, status and when to show the result', () {
    final waiting = ProfileRequest.fromJson(_pending());
    expect(waiting.isWaiting, isTrue);
    expect(waiting.changes.map((c) => '${c.label}: ${c.from} → ${c.to}'), [
      'Email: murugan@example.com → murugan.s@gmail.com',
      'Skills: CCTV, Network → CCTV, Electrical',
    ]);

    final now = DateTime(2026, 12, 31, 12);
    final rejected = ProfileRequest.fromJson({
      'id': 't2',
      'status': 'rejected',
      'rejectReason': ' Send your new certificate first ',
      'reviewedAt': now.subtract(const Duration(days: 2)).toUtc().toIso8601String(),
    });
    expect(rejected.rejectReason, 'Send your new certificate first');
    expect(rejected.shouldShowResult(now), isTrue);
    expect(rejected.shouldShowResult(now.add(const Duration(days: 6))), isFalse); // old news after a week
    expect(ProfileRequest.fromJson({'id': 't3', 'status': 'cancelled'}).shouldShowResult(now), isFalse);
  });

  test('the store sends, shows the server message on a refusal, and cancels', () async {
    final seen = <RequestOptions>[];
    final store = ProfileRequestStore(_server(seen: seen));
    await store.load();
    expect(store.enabled, isTrue);
    expect(store.request, isNull);

    expect(await store.send({'email': 'murugan.s@gmail.com'}), isNull);
    expect(seen.last.method, 'POST');
    expect(seen.last.data, {'email': 'murugan.s@gmail.com'});
    expect(store.request?.isWaiting, isTrue);

    expect(await store.cancel(), isNull);
    expect(store.request?.status, ProfileRequestStatus.cancelled);

    final refused = ProfileRequestStore(_server(seen: seen, postStatus: 409));
    expect(await refused.send({'bio': 'x'}), 'You already have a change request waiting for the CoreCraft team.');
  });

  group('Profile banner', () {
    tearDown(() async => getIt.reset());

    Future<void> showBanner(WidgetTester tester, Map<String, dynamic>? latest) async {
      final store = ProfileRequestStore(_server(seen: [], latest: latest));
      getIt.registerSingleton<ProfileRequestStore>(store);
      // Dio needs the real clock (widget tests run on a fake one).
      await tester.runAsync(store.load);
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ProfileRequestBanner())));
    }

    testWidgets('waiting request → "waiting for the CoreCraft team"', (tester) async {
      await showBanner(tester, _pending());
      expect(find.text('Your profile changes are waiting for the CoreCraft team.'), findsOneWidget);
    });

    testWidgets('rejected → the reason; nothing when there is no request', (tester) async {
      await showBanner(tester, {
        'id': 't2',
        'status': 'rejected',
        'rejectReason': 'Send your new certificate first',
        'reviewedAt': DateTime.now().toUtc().toIso8601String(),
      });
      expect(find.text('Your profile changes were not approved: Send your new certificate first'), findsOneWidget);
    });

    testWidgets('no request → no banner', (tester) async {
      await showBanner(tester, null);
      expect(find.byType(Text), findsNothing);
    });
  });
}
