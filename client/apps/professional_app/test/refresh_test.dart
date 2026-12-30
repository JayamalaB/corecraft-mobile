import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/account/account_gate.dart';
import 'package:professional_app/features/my_profile/my_profile_store.dart';
import 'package:professional_app/shared/refresh.dart';

/// A Dio whose GET /professional/me works until [online] is set to false.
class _Network {
  bool online = true;

  late final Dio dio = Dio()
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (!online) {
            handler.reject(DioException(requestOptions: options, type: DioExceptionType.connectionError));
            return;
          }
          handler.resolve(
            Response(
              requestOptions: options,
              data: options.path.endsWith('/ratings')
                  ? {'data': null}
                  : {
                      'data': {
                        'profile': {'name': 'Hari Prasad', 'status': 'pending'},
                        'isRegistered': true,
                      },
                    },
            ),
          );
        },
      ),
    );
}

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  test('a failed refresh keeps the last known status (no tabs for a partner under review)', () async {
    final network = _Network();
    final store = MyProfileStore(network.dio);
    await store.load();
    expect(store.access, AccountAccess.underReview);
    expect(store.isFresh, isTrue);

    network.online = false;
    await store.load(force: true);
    expect(store.access, AccountAccess.underReview); // was "open" before 30 Dec
    expect(store.isFresh, isFalse);
    expect(store.profile?.name, 'Hari Prasad'); // the screen keeps its data
  });

  testWidgets('pull-to-refresh says so when it could not get fresh data', (tester) async {
    var fresh = true;
    var loads = 0;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => refreshOrTell(context, () async => loads++, gotFresh: () => fresh),
            child: const Text('Refresh'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Refresh'));
    await tester.pump();
    expect(loads, 1);
    expect(find.text(kRefreshFailed), findsNothing);

    fresh = false;
    await tester.tap(find.text('Refresh'));
    await tester.pump();
    expect(loads, 2);
    expect(find.text(kRefreshFailed), findsOneWidget);
  });

  testWidgets('back in the app after a while → reload; a quick glance away → nothing', (tester) async {
    var reloads = 0;
    await tester.pumpWidget(
      _app(RefreshOnResume(after: const Duration(hours: 1), onResume: () => reloads++, child: const Text('Home'))),
    );
    // A short trip away: no reload.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(reloads, 0);

    // Long enough away (zero wait here): reload once on coming back.
    await tester.pumpWidget(
      _app(RefreshOnResume(after: Duration.zero, onResume: () => reloads++, child: const Text('Home'))),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(reloads, 1);
  });

  testWidgets('the under-review screen can be pulled down to check again', (tester) async {
    var checks = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AccountStatusView(
          access: AccountAccess.underReview,
          onCheckAgain: () {},
          onRefresh: () async => checks++,
          onLogOut: () {},
        ),
      ),
    );
    expect(find.text('Your account is under review'), findsOneWidget);
    await tester.fling(find.text('Your account is under review'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(checks, 1);
  });
}
