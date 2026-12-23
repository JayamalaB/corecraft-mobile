// DEMO DATA — for building the UI before the APIs exist.
// Phase 3 replaces this with GET /professional/me (name, verification) and
// GET /professional/profile/ratings (average, star counts, recent reviews) from MongoDB.

class PartnerProfile {
  const PartnerProfile({
    required this.name,
    required this.isVerified,
    required this.rating,
    required this.reviewCount,
    required this.starCounts,
    required this.recentReviews,
    required this.hasUnreadNotifications,
  });

  final String name;
  final bool isVerified;
  final double rating;
  final int reviewCount;

  /// How many reviews gave 5, 4, 3, 2 and 1 stars (index 0 = 5 stars).
  final List<int> starCounts;
  final List<Review> recentReviews;
  final bool hasUnreadNotifications;

  /// "Ravi Kumar" → "RK"
  String get initials => name
      .split(' ')
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part[0].toUpperCase())
      .join();
}

class Review {
  const Review({
    required this.customer,
    required this.service,
    required this.stars,
    required this.comment,
  });

  final String customer;
  final String service;
  final int stars;
  final String comment;
}

const demoProfile = PartnerProfile(
  name: 'Ravi Kumar',
  isVerified: true,
  rating: 4.8,
  reviewCount: 48,
  starCounts: [39, 7, 2, 0, 0],
  hasUnreadNotifications: true,
  recentReviews: [
    Review(
      customer: 'Priya S',
      service: 'CCTV installation',
      stars: 5,
      comment: 'Neat cabling and set up the camera app on my phone. Very professional.',
    ),
    Review(
      customer: 'Karthik R',
      service: 'LAN cabling',
      stars: 4,
      comment: 'Good work, came a little late but finished on time.',
    ),
  ],
);
