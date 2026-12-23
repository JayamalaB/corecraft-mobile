// DEMO DATA — for building the UI before the APIs exist.
// Phase 1 replaces this with GET /professional/me (name and rating from the profile).
// Jobs, the open job request and this week's earnings come from JobsStore.

class PartnerSummary {
  const PartnerSummary({required this.partnerName, required this.rating});

  final String partnerName;
  final double rating;
}

const demoPartnerSummary = PartnerSummary(partnerName: 'Ravi Kumar', rating: 4.8);
