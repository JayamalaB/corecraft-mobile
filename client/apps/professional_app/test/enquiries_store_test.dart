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
}
