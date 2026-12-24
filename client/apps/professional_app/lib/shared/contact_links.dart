import 'package:url_launcher/url_launcher.dart';

/// Links that open the phone's dialer, WhatsApp or a maps app (customers, CoreCraft support).
abstract final class ContactLinks {
  /// "9710000000", "+91 97100 00000" or "919710000000" → "919710000000"; null if too short.
  /// The admin panel stores Indian numbers without +91 (10 digits).
  static String? _international(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) return null;
    return digits.length == 10 ? '91$digits' : digits;
  }

  /// tel:+919710000000. Null when there is no usable number.
  static Uri? call(String phone) {
    final full = _international(phone);
    return full == null ? null : Uri(scheme: 'tel', path: '+$full');
  }

  /// https://wa.me/919710000000 — opens a WhatsApp chat (the app when installed).
  static Uri? whatsapp(String phone) {
    final full = _international(phone);
    return full == null ? null : Uri.https('wa.me', '/$full');
  }

  /// mailto:support@… Null when empty.
  static Uri? email(String address) {
    final text = address.trim();
    return text.contains('@') ? Uri(scheme: 'mailto', path: text) : null;
  }

  /// A Google Maps search for the address. On phones it opens the Maps app when installed,
  /// otherwise the browser. Null when the address is empty.
  static Uri? directions(String address) {
    final text = address.trim();
    if (text.isEmpty) return null;
    return Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': text});
  }

  /// Opens [uri] outside the app. False when nothing could open it.
  static Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
