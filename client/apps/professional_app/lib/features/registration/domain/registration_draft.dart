import 'package:flutter/material.dart';

/// Status of one KYC item, as the partner sees it.
enum KycItemStatus { missing, underVerification, verified }

class BankAccount {
  const BankAccount({required this.holderName, required this.accountNumber, required this.ifsc});

  final String holderName;
  final String accountNumber;
  final String ifsc;

  /// "XXXX 4321"
  String get masked =>
      'XXXX ${accountNumber.length > 4 ? accountNumber.substring(accountNumber.length - 4) : accountNumber}';
}

/// Everything the partner fills in across the 4 registration steps.
/// Kept in one place so going back and forward keeps their answers.
///
/// TODO(phase-1): load from GET /professional/me and save each step with
/// PUT /professional/profile, /kyc, /skills-area and /availability.
class RegistrationDraft extends ChangeNotifier {
  // Step 1 — profile
  String partnerTypeId = 'freelancer';
  String fullName = '';
  String email = '';
  String city = 'Pollachi';

  // Step 2 — KYC (demo starting state: photo done, Aadhaar being checked)
  final Map<String, KycItemStatus> kyc = {
    'photo': KycItemStatus.verified,
    'aadhaar': KycItemStatus.underVerification,
  };
  BankAccount? bankAccount;

  // Step 3 — skills and service area
  final Set<String> skillIds = {'cctv-installation', 'cctv-repair', 'biometric', 'lan-cabling'};
  int experienceYears = 5;
  double travelKm = 15;
  final List<String> serviceAreas = ['Pollachi', 'Coimbatore'];

  // Step 4 — availability
  bool isOnline = true;

  /// 1 = Monday … 7 = Sunday (same as DateTime.weekday).
  final Set<int> workingDays = {1, 2, 3, 4, 5, 6};
  TimeOfDay workFrom = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay workTo = const TimeOfDay(hour: 19, minute: 0);
  final List<DateTime> leaveDates = [DateTime(DateTime.now().year, 12, 25)];

  KycItemStatus kycStatus(String id) =>
      id == 'bank' ? (bankAccount == null ? KycItemStatus.missing : KycItemStatus.underVerification)
                   : (kyc[id] ?? KycItemStatus.missing);

  /// Call after changing any field so the screens redraw.
  void update(VoidCallback change) {
    change();
    notifyListeners();
  }
}
