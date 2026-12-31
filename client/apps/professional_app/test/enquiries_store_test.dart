import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/enquiries/enquiries_store.dart';

/// Answers GET /professional/enquiries like the server does.
Dio _fakeDio(Map<String, dynamic> data) => Dio()
  ..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(Response(requestOptions: options, data: {'data': data})),
    ),
  );

void main() {
  test('splits new enquiries from my quotes, with the customer answer', () async {
    final store = EnquiriesStore(
      _fakeDio({
        'canQuote': true,
        'enquiries': [
          {
            'id': 'a', 'code': 'EN-00003', 'title': 'Network cabling for new office', 'service': 'Office Network Cabling',
            'city': 'Pollachi', 'status': 'quoted', 'createdAt': '2026-12-07T04:30:00.000Z', 'quoteCount': 3, 'myQuote': null,
          },
          {
            'id': 'b', 'code': 'EN-00001', 'title': 'Install 8 cameras in warehouse', 'status': 'accepted', 'quoteCount': 1,
            'myQuote': {'amount': 14000, 'etaDays': 3, 'message': 'Includes material', 'customerStatus': 'approved'},
          },
          {'id': 'c', 'code': 'EN-00009', 'title': 'Old one', 'status': 'closed', 'myQuote': null},
        ],
      }),
    );
    await store.load();
    expect(store.state, EnquiriesLoadState.loaded);
    expect(store.canQuote, isTrue);
    expect(store.newEnquiries.map((e) => e.code), ['EN-00003']); // closed ones never count as new
    expect(store.myQuotes.single.myQuote!.amount, 14000);
    expect(store.myQuotes.single.myQuote!.answer, QuoteAnswer.approved);

    store.clear();
    expect(store.enquiries, isEmpty);
    expect(store.state, EnquiriesLoadState.idle);
  });

  test('offline partner: canQuote false', () async {
    final store = EnquiriesStore(_fakeDio({'canQuote': false, 'enquiries': <Object>[]}));
    await store.load();
    expect(store.canQuote, isFalse);
    expect(store.newEnquiries, isEmpty);
  });

  test('send quote: posts amount/days/message, shows my quote; a refusal gives the server message', () async {
    final sent = <String>[];
    var alreadyQuoted = false;
    Map<String, dynamic> list({Map<String, dynamic>? mine}) => {
          'canQuote': true,
          'enquiries': [
            {'id': 'a', 'code': 'EN-00003', 'title': 'Cabling', 'status': mine == null ? 'open' : 'quoted', 'myQuote': mine},
          ],
        };
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            sent.add('${options.method} ${options.path} ${options.data}');
            if (options.method == 'GET') {
              return handler.resolve(Response(requestOptions: options, data: {'data': list()}));
            }
            if (alreadyQuoted) {
              return handler.reject(DioException(
                requestOptions: options,
                response: Response(
                  requestOptions: options,
                  statusCode: 409,
                  data: {'error': {'code': 'CONFLICT', 'message': 'You have already sent a quote for this enquiry.'}},
                ),
                type: DioExceptionType.badResponse,
              ));
            }
            final body = options.data as Map<String, Object>;
            return handler.resolve(Response(
              requestOptions: options,
              statusCode: 201,
              data: {'data': list(mine: {...body, 'customerStatus': 'pending'})},
            ));
          },
        ),
      );
    final store = EnquiriesStore(dio);
    await store.load();
    expect(store.newEnquiries.single.code, 'EN-00003');

    final error = await store.sendQuote('a', amount: 14000, etaDays: 3, message: '  With DVR  ');
    expect(error, isNull);
    expect(sent.last, 'POST /professional/enquiries/a/quote {amount: 14000, etaDays: 3, message: With DVR}');
    expect(store.newEnquiries, isEmpty);
    final e = store.myQuotes.single;
    expect(e.myQuote!.amount, 14000);
    expect(e.canEditMyQuote, isTrue);
    expect(store.busy, isFalse);

    // Empty message is left out; a 409 shows the server's words and reloads the list.
    alreadyQuoted = true;
    final refused = await store.editQuote('a', amount: 15000, etaDays: 2, message: '   ');
    expect(sent[sent.length - 2], 'PUT /professional/enquiries/a/quote {amount: 15000, etaDays: 2}');
    expect(refused, 'You have already sent a quote for this enquiry.');
    expect(sent.last, startsWith('GET /professional/enquiries'));
  });

  test('a quote can be changed only while the customer has not decided and the enquiry is open', () {
    Enquiry e(String status, String answer) => Enquiry.fromJson({
          'id': 'x', 'code': 'EN-1', 'title': 't', 'status': status,
          'myQuote': {'amount': 100, 'etaDays': 1, 'customerStatus': answer},
        });
    expect(e('quoted', 'pending').canEditMyQuote, isTrue);
    expect(e('quoted', 'approved').canEditMyQuote, isFalse);
    expect(e('accepted', 'pending').canEditMyQuote, isFalse);
    expect(Enquiry.fromJson({'id': 'y', 'status': 'open'}).canEditMyQuote, isFalse);
  });
}
