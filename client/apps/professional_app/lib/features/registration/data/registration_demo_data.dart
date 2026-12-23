// DEMO DATA — option lists for the 4 registration steps.
// Phase 1 replaces these with one call (e.g. GET /professional/options) that reads the
// partner_types, service_areas, categories/services and kyc_document_types collections,
// so an admin can change them without a new app release.

class PartnerTypeOption {
  const PartnerTypeOption(this.id, this.title, this.subtitle);

  final String id;
  final String title;
  final String subtitle;
}

class SkillOption {
  const SkillOption(this.id, this.label);

  final String id;
  final String label;
}

class SkillGroup {
  const SkillGroup(this.title, this.skills);

  final String title;
  final List<SkillOption> skills;
}

enum KycDocumentKind { upload, bankAccount }

class KycDocumentType {
  const KycDocumentType({
    required this.id,
    required this.title,
    required this.hint,
    required this.isRequired,
    this.kind = KycDocumentKind.upload,
  });

  final String id;
  final String title;

  /// Shown under the title while nothing is uploaded ("ITI, diploma or vendor").
  final String hint;
  final bool isRequired;
  final KycDocumentKind kind;
}

const demoPartnerTypes = [
  PartnerTypeOption('freelancer', 'Freelancer', 'Independent technician'),
  PartnerTypeOption('service_provider', 'Service provider', 'Small service business'),
  PartnerTypeOption('company', 'Company or agency', 'Registered business'),
  PartnerTypeOption('installation_team', 'Installation team', 'A team of technicians'),
];

const demoCities = ['Pollachi', 'Coimbatore', 'Tiruppur', 'Udumalpet'];

/// Areas a partner can add to their service area (filtered by what they already chose).
const demoServiceAreas = [
  'Pollachi',
  'Coimbatore',
  'Kinathukadavu',
  'Anaimalai',
  'Udumalpet',
  'Tiruppur',
];

const demoSkillGroups = [
  SkillGroup('Security systems', [
    SkillOption('cctv-installation', 'CCTV installation'),
    SkillOption('cctv-repair', 'CCTV repair'),
    SkillOption('biometric', 'Biometric'),
    SkillOption('video-door-phone', 'Video door phone'),
  ]),
  SkillGroup('Network', [
    SkillOption('lan-cabling', 'LAN cabling'),
    SkillOption('wifi-setup', 'Wi-Fi setup'),
    SkillOption('router-setup', 'Router setup'),
  ]),
  SkillGroup('Electrical', [
    SkillOption('house-wiring', 'House wiring'),
    SkillOption('inverter-ups', 'Inverter and UPS'),
  ]),
];

const demoKycDocumentTypes = [
  KycDocumentType(id: 'photo', title: 'Profile photo', hint: 'Required', isRequired: true),
  KycDocumentType(id: 'aadhaar', title: 'Aadhaar card', hint: 'Required', isRequired: true),
  KycDocumentType(id: 'pan', title: 'PAN card', hint: 'Required', isRequired: true),
  KycDocumentType(
    id: 'skill-certificate',
    title: 'Skill certificate',
    hint: 'Optional · ITI, diploma or vendor',
    isRequired: false,
  ),
  KycDocumentType(
    id: 'bank',
    title: 'Bank account',
    hint: 'For your payouts',
    isRequired: true,
    kind: KycDocumentKind.bankAccount,
  ),
];
