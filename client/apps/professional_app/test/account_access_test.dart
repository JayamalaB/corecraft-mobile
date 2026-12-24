import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/account/account_gate.dart';
import 'package:professional_app/features/my_profile/my_profile_store.dart';

/// A Dio that answers GET /professional/me with [profile] (null = no record for this number).
Dio _meDio(Map<String, dynamic>? profile) => Dio()
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(
        Response(
          requestOptions: options,
          data: options.path.endsWith('/ratings')
              ? {'data': null}
              : {
                  'data': {'profile': profile, 'isRegistered': profile != null},
                },
        ),
      ),
    ),
  );

Future<AccountAccess> _accessFor(Map<String, dynamic>? profile) async {
  final store = MyProfileStore(_meDio(profile));
  await store.load();
  return store.access;
}

void main() {
  group('Account access from the partner status (admin panel)', () {
    test('active, or no status set → open', () async {
      expect(await _accessFor({'name': 'Murugan S', 'status': 'active'}), AccountAccess.open);
      expect(await _accessFor({'name': 'Murugan S'}), AccountAccess.open);
    });

    test('pending / rejected / suspended / no record', () async {
      expect(await _accessFor({'name': 'A', 'status': 'pending'}), AccountAccess.underReview);
      expect(await _accessFor({'name': 'A', 'status': 'rejected'}), AccountAccess.rejected);
      expect(await _accessFor({'name': 'A', 'status': 'suspended'}), AccountAccess.suspended);
      expect(await _accessFor(null), AccountAccess.notRegistered);
    });

    test('before loading it is "checking"; if loading fails the app stays open', () async {
      final failing = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) => handler.reject(
              DioException(requestOptions: options, type: DioExceptionType.connectionError),
            ),
          ),
        );
      final store = MyProfileStore(failing);
      expect(store.access, AccountAccess.checking);
      await store.load();
      expect(store.access, AccountAccess.open);
    });

    test('only active partners can go online', () {
      expect(MyProfile.fromJson({'status': 'active'}).canWork, isTrue);
      expect(MyProfile.fromJson({}).canWork, isTrue);
      expect(MyProfile.fromJson({'status': 'suspended'}).canWork, isFalse);
    });
  });

  group('KYC documents from the record', () {
    test('reads type, masked number and status', () {
      final me = MyProfile.fromJson({
        'documents': [
          {'docType': 'aadhaar', 'number': '••••9012', 'fileUrl': '/files/a.jpg', 'status': 'approved'},
          {'docType': 'pan', 'number': '••••234F', 'status': 'pending'},
          {'docType': 'gst_cert', 'status': 'rejected'},
          {'docType': 'photo'},
        ],
      });
      final docs = me.documents;
      expect(docs.map((d) => d.title), ['Aadhaar card', 'PAN card', 'Gst cert', 'Profile photo']);
      expect(docs.map((d) => d.status), [
        DocumentStatus.approved,
        DocumentStatus.pending,
        DocumentStatus.rejected,
        DocumentStatus.pending, // no status yet = waiting for the team
      ]);
      expect(docs.first.number, '••••9012');
      expect(me.documentCount, 4);
    });

    test('the real admin-panel types: id_proof and address_proof', () {
      final me = MyProfile.fromJson({
        'documents': [
          {'docType': 'id_proof', 'number': '••••1234', 'status': 'approved'},
          {'docType': 'address_proof', 'status': 'pending'},
        ],
      });
      expect(me.documents.map((d) => d.title), ['Other ID proof', 'Address proof']);
    });

    test('kept when the Online switch changes', () {
      final me = MyProfile.fromJson({
        'documents': [
          {'docType': 'pan', 'status': 'approved'},
        ],
      });
      expect(me.withAvailability(true).documents.single.title, 'PAN card');
    });
  });

  testWidgets('status screen: under review, with Check again and Log out', (tester) async {
    var checked = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AccountStatusView(
          access: AccountAccess.underReview,
          onCheckAgain: () => checked++,
          onLogOut: () {},
        ),
      ),
    );
    expect(find.text('Your account is under review'), findsOneWidget);
    await tester.tap(find.text('Check again'));
    expect(checked, 1);
    expect(find.text('Log out'), findsOneWidget);
  });
}
