import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/features/app_status/app_status.dart';

/// settings.app as GET /public/app-config sends it (values from the real shared DB).
Map<String, dynamic> app({bool maintenance = false, bool force = false, String androidMin = '1.0.0'}) => {
      'android': {'latest': '1.0.0', 'min': androidMin},
      'ios': {'latest': '1.0.0', 'min': '1.0.0'},
      'forceUpdate': force,
      'maintenanceMode': maintenance,
      'support': {'phone': '95978 42418', 'email': null, 'whatsapp': null, 'hours': '9 AM - 6 PM'},
    };

void main() {
  test('version compare', () {
    expect(isOlderVersion('1.0.0', '1.0.1'), isTrue);
    expect(isOlderVersion('1.2.0', '1.10.0'), isTrue); // numbers, not text
    expect(isOlderVersion('1.0.0', '1.0.0'), isFalse);
    expect(isOlderVersion('2.0', '1.9.9'), isFalse);
  });

  test('today\'s real settings (1.0.0, no maintenance) never block', () {
    expect(blockFor(app(), platform: TargetPlatform.android, isWeb: false), isNull);
    expect(blockFor(null), isNull); // no settings found
  });

  test('maintenance blocks everywhere, with the support contact', () {
    final block = blockFor(app(maintenance: true), isWeb: true)!;
    expect(block.reason, AppBlockReason.maintenance);
    expect(block.supportPhone, '95978 42418');
  });

  test('an old version is blocked only when forceUpdate is on (and never on web)', () {
    final old = app(force: true, androidMin: '1.1.0');
    expect(blockFor(old, platform: TargetPlatform.android, isWeb: false)!.reason, AppBlockReason.updateRequired);
    expect(blockFor(app(androidMin: '1.1.0'), platform: TargetPlatform.android, isWeb: false), isNull);
    expect(blockFor(old, isWeb: true), isNull);
    expect(blockFor(old, platform: TargetPlatform.iOS, isWeb: false), isNull); // iOS min is 1.0.0
  });
}
