import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/app/di.dart';
import 'package:professional_app/features/enquiries/enquiries_store.dart';
import 'package:professional_app/features/enquiries/enquiries_tab.dart';

void main() {
  tearDown(() async => getIt.reset());

  Future<List<String>> pumpForm(WidgetTester tester, Enquiry enquiry) async {
    final sent = <String>[];
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            sent.add('${options.method} ${options.data}');
            handler.resolve(Response(requestOptions: options, statusCode: 201, data: {'data': {'canQuote': true, 'enquiries': <Object>[]}}));
          },
        ),
      );
    getIt.registerSingleton<EnquiriesStore>(EnquiriesStore(dio));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: QuoteForm(enquiry: enquiry)))));
    return sent;
  }

  testWidgets('new quote: asks for a price, then the button shows the amount', (tester) async {
    final sent = await pumpForm(tester, Enquiry.fromJson({'id': 'a', 'code': 'EN-00003', 'title': 'Cabling', 'status': 'open'}));
    expect(find.text('Send quote'), findsWidgets);

    await tester.tap(find.widgetWithText(FilledButton, 'Send quote'));
    await tester.pump();
    expect(find.text('Enter your price in rupees.'), findsOneWidget);
    expect(sent, isEmpty);

    await tester.enterText(find.byKey(const ValueKey('quote-amount')), '14000');
    await tester.tap(find.byTooltip('More days'));
    await tester.pump();
    expect(find.text('2 days'), findsOneWidget);
    expect(find.text('Send quote of ₹14,000'), findsOneWidget);
  });

  testWidgets('change quote: filled with my quote, refuses "no change"', (tester) async {
    final sent = await pumpForm(
      tester,
      Enquiry.fromJson({
        'id': 'a', 'code': 'EN-00003', 'title': 'Cabling', 'status': 'quoted',
        'myQuote': {'amount': 12000, 'etaDays': 4, 'message': 'With DVR', 'customerStatus': 'pending'},
      }),
    );
    expect(find.text('Change my quote'), findsOneWidget);
    expect(find.text('4 days'), findsOneWidget);
    expect(find.text('With DVR'), findsOneWidget);

    await tester.tap(find.text('Save my quote of ₹12,000'));
    await tester.pump();
    expect(find.text("You haven't changed anything yet."), findsOneWidget);
    expect(sent, isEmpty);
  });
}
