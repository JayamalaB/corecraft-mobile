import 'package:flutter_test/flutter_test.dart';
import 'package:professional_app/shared/contact_links.dart';

void main() {
  group('Call link', () {
    test('admin-panel numbers (10 digits) get +91', () {
      expect(ContactLinks.call('9710000000').toString(), 'tel:+919710000000');
    });

    test('numbers already with 91 / +91 / spaces stay the same number', () {
      expect(ContactLinks.call('+91 97100 00000').toString(), 'tel:+919710000000');
      expect(ContactLinks.call('919710000000').toString(), 'tel:+919710000000');
    });

    test('no number → no link', () {
      expect(ContactLinks.call(''), isNull);
      expect(ContactLinks.call('12345'), isNull);
    });
  });

  group('Directions link', () {
    test('Google Maps search with the address encoded', () {
      final uri = ContactLinks.directions('12, Main Road, Pollachi')!;
      expect(uri.host, 'www.google.com');
      expect(uri.queryParameters['api'], '1');
      expect(uri.queryParameters['query'], '12, Main Road, Pollachi');
    });

    test('empty address → no link', () {
      expect(ContactLinks.directions('  '), isNull);
    });
  });
}
