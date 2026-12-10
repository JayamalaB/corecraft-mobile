import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/di.dart';

Future<void> bootstrap(AppConfig config, Widget Function() appBuilder) async {
  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      FlutterError.onError = (details) {
        // TODO: Replace with FirebaseCrashlytics.instance.recordFlutterFatalError(details)
        // after placing google-services.json and running flutterfire configure.
        FlutterError.presentError(details);
      };

      await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

      // TODO: await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      // TODO: await NotificationService.initialize();

      await configureDependencies(config);

      runApp(appBuilder());
    },
    (error, stack) {
      // TODO: FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      AppLogger.e('Uncaught error', error: error, stackTrace: stack);
    },
  );
}
