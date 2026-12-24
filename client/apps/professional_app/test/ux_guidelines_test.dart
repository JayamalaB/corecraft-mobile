import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/app_status/app_status.dart';
import 'package:professional_app/features/jobs/data/job_from_api.dart';
import 'package:professional_app/features/my_jobs/presentation/my_jobs_screen.dart';
import 'package:professional_app/shared/contact_links.dart';
import 'package:professional_app/shared/friendly_error.dart';
import 'package:professional_app/shared/offline_cache.dart';
import 'package:professional_app/shared/widgets/saved_data_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A fake network: answers with [body], or fails like a phone without internet.
class _FakeNetwork implements HttpClientAdapter {
  Object? body = {'data': 'fresh'};
  bool offline = false;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    if (offline) throw const SocketException('No internet');
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('Works on low networks (offline cache)', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('offline: the last good answer comes back, marked with the time it was saved', () async {
      final network = _FakeNetwork();
      final dio = Dio()
        ..httpClientAdapter = network
        ..interceptors.add(OfflineCache());

      final fresh = await dio.get<dynamic>('/professional/jobs');
      expect(OfflineCache.savedAt(fresh), isNull); // straight from the server

      network.offline = true;
      final saved = await dio.get<dynamic>('/professional/jobs');
      expect(saved.data, {'data': 'fresh'});
      expect(OfflineCache.savedAt(saved), isNotNull);
    });

    test('nothing saved, other paths, and after clear(): the normal error', () async {
      final network = _FakeNetwork()..offline = true;
      final dio = Dio()
        ..httpClientAdapter = network
        ..interceptors.add(OfflineCache());
      await expectLater(dio.get<dynamic>('/professional/jobs'), throwsA(isA<DioException>()));

      network.offline = false;
      await dio.get<dynamic>('/professional/jobs');
      await dio.get<dynamic>('/public/app-config'); // not a saved screen
      await OfflineCache.clear();
      network.offline = true;
      await expectLater(dio.get<dynamic>('/professional/jobs'), throwsA(isA<DioException>()));
      await expectLater(dio.get<dynamic>('/public/app-config'), throwsA(isA<DioException>()));
    });
  });

  group('Clear status messages', () {
    final options = RequestOptions(path: '/x');
    test('no internet → simple text, never Dio\'s own text', () {
      final e = DioException(requestOptions: options, type: DioExceptionType.connectionError, message: 'The connection errored: …');
      expect(friendlyError(e, 'fallback'), kNoInternetMessage);
    });

    test("the server's message is shown as it is; a server crash gets a plain text", () {
      DioException withBody(int status, Object? body) => DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: Response(requestOptions: options, statusCode: status, data: body),
          );
      expect(
        friendlyError(withBody(409, {'error': {'message': 'This job was just changed by the CoreCraft team'}}), 'fallback'),
        'This job was just changed by the CoreCraft team',
      );
      expect(friendlyError(withBody(500, null), 'fallback'), startsWith('Something went wrong'));
      expect(friendlyError(withBody(400, null), 'fallback'), 'fallback');
    });
  });

  test('Search in My jobs: service, customer, booking code or area', () {
    final job = jobFromApi({
      'code': 'BK-00034', 'status': 'completed', 'scheduledAt': '2026-12-23T05:00:00.000Z', 'title': 'CCTV Camera Installation',
      'customerName': 'Arun Kumar', 'city': 'Pollachi', 'total': 225,
    })!;
    expect(jobMatches(job, ''), isTrue);
    expect(jobMatches(job, 'cctv'), isTrue);
    expect(jobMatches(job, 'arun'), isTrue);
    expect(jobMatches(job, 'bk-00034'), isTrue);
    expect(jobMatches(job, 'pollachi'), isTrue);
    expect(jobMatches(job, 'plumber'), isFalse);
  });

  group('Easy help (support contact from settings.app)', () {
    test('reads phone, WhatsApp, email and hours; WhatsApp falls back to the phone', () {
      final c = SupportContact.fromApp({
        'support': {'phone': '95978 42418', 'whatsapp': null, 'email': 'help@corecraft.in', 'hours': '9 AM – 7 PM'},
      });
      expect(c.phone, '95978 42418');
      expect(c.whatsapp, '95978 42418');
      expect(c.isEmpty, isFalse);
      expect(ContactLinks.whatsapp(c.whatsapp!).toString(), 'https://wa.me/919597842418');
      expect(ContactLinks.email(c.email!).toString(), 'mailto:help@corecraft.in');
      expect(SupportContact.fromApp(null).isEmpty, isTrue);
    });
  });

  test('saved time text', () {
    final now = DateTime(2026, 12, 24, 18);
    expect(SavedDataBanner.when(DateTime(2026, 12, 24, 10, 42), now: now), 'today, 10:42 AM');
    expect(SavedDataBanner.when(DateTime(2026, 12, 12, 15, 5), now: now), '12 Dec, 3:05 PM');
  });
}
