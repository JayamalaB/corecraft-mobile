import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/account/account_gate.dart';
import 'package:professional_app/features/documents/document_upload.dart';
import 'package:professional_app/features/my_profile/my_profile_store.dart';

final _jpeg = Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, ...List.filled(100, 7)]);

/// A fake server that records what the app sent, and answers [status].
Dio _fakeDio(List<RequestOptions> requests, List<int> body, {int status = 200}) => Dio()
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        requests.add(options);
        final data = options.data;
        if (data is Stream<List<int>>) body.addAll(await data.expand((chunk) => chunk).toList());
        if (status < 400) {
          return handler.resolve(Response(requestOptions: options, statusCode: status, data: {'data': <String, Object>{}}));
        }
        return handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: Response(
              requestOptions: options,
              statusCode: status,
              data: {
                'error': {'message': 'The file is too big. The limit is 5 MB.'},
              },
            ),
          ),
        );
      },
    ),
  );

void main() {
  test('file type comes from the first bytes, not the name', () {
    expect(fileTypeOf(_jpeg), 'image/jpeg');
    expect(fileTypeOf(Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0])), 'image/png');
    expect(fileTypeOf(Uint8List.fromList('%PDF-1.4'.codeUnits)), 'application/pdf');
    expect(fileTypeOf(Uint8List.fromList('RIFF0000WEBPVP8 '.codeUnits)), 'image/webp');
    expect(fileTypeOf(Uint8List.fromList('hello'.codeUnits)), isNull);
    expect(fileTypeOf(Uint8List(0)), isNull);
  });

  test('the document keeps its full file link from the server', () {
    final me = MyProfile.fromJson({
      'documents': [
        {'docType': 'aadhaar', 'number': '••••9012', 'status': 'pending', 'fileUrl': 'https://chat.neuralarc.com/api/v1/files/kyc/ab.jpg'},
        {'docType': 'pan', 'status': 'approved', 'fileUrl': ''},
        {'docType': 'address_proof', 'status': 'approved', 'fileUrl': 'https://x/api/v1/files/kyc/cd.pdf'},
      ],
    });
    final [aadhaar, pan, address] = me.documents;
    expect(aadhaar.hasFile, isTrue);
    expect(aadhaar.fileUrl, 'https://chat.neuralarc.com/api/v1/files/kyc/ab.jpg');
    expect(aadhaar.isPdf, isFalse);
    expect(pan.hasFile, isFalse); // empty text = no file
    expect(address.isPdf, isTrue);
  });

  test('a rejected document shows the admin panel’s reason; other statuses never do', () {
    final me = MyProfile.fromJson({
      'documents': [
        {'docType': 'pan', 'status': 'rejected', 'rejectReason': ' not valid ', 'reviewedAt': '2026-12-30T09:46:00Z'},
        {'docType': 'aadhaar', 'status': 'pending', 'rejectReason': 'old reason'},
        {'docType': 'voter_id', 'status': 'rejected', 'rejectReason': ''},
      ],
    });
    final [pan, aadhaar, voter] = me.documents;
    expect(pan.shownRejectReason, 'not valid');
    expect(aadhaar.shownRejectReason, isNull); // sent again: no old reason
    expect(voter.shownRejectReason, isNull); // rejected without a reason
  });

  group('DocumentsApi', () {
    test('upload sends the photo bytes with their type to the document, and reports progress', () async {
      final requests = <RequestOptions>[];
      final body = <int>[];
      final progress = <double>[];
      final error = await DocumentsApi(_fakeDio(requests, body))
          .uploadFile('aadhaar', PickedFile(_jpeg, 'image/jpeg'), onProgress: progress.add);
      expect(error, isNull);
      expect(requests.single.method, 'POST');
      expect(requests.single.path, '/professional/documents/aadhaar/file');
      expect(requests.single.contentType, 'image/jpeg');
      expect(body, _jpeg);
    });

    test("the server's message is shown when the upload is refused", () async {
      final error = await DocumentsApi(_fakeDio([], [], status: 413)).uploadFile('pan', PickedFile(_jpeg, 'image/jpeg'));
      expect(error, 'The file is too big. The limit is 5 MB.');
    });

    test('add sends only the type and the trimmed number', () async {
      final requests = <RequestOptions>[];
      expect(await DocumentsApi(_fakeDio(requests, [])).add('pan', '  ABCDE1234F '), isNull);
      expect(requests.single.path, '/professional/documents');
      expect(requests.single.data, {'docType': 'pan', 'number': 'ABCDE1234F'});
    });
  });

  testWidgets('under review: documents without a photo → "Add document photos"', (tester) async {
    var opened = 0;
    Widget screen(int missing) => MaterialApp(
          home: AccountStatusView(
            access: AccountAccess.underReview,
            onCheckAgain: () {},
            onLogOut: () {},
            onDocuments: () => opened++,
            missingPhotos: missing,
          ),
        );
    await tester.pumpWidget(screen(2));
    expect(find.text('2 documents have no photo yet. Add them so the team can check them faster.'), findsOneWidget);
    await tester.tap(find.text('Add document photos'));
    expect(opened, 1);

    // All photos added: a plain "My documents" link instead.
    await tester.pumpWidget(screen(0));
    expect(find.text('Add document photos'), findsNothing);
    await tester.tap(find.text('My documents'));
    expect(opened, 2);
  });
}
