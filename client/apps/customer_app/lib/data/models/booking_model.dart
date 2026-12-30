class TimelineEntryModel {
  const TimelineEntryModel({
    required this.status,
    required this.at,
    this.note,
    this.byName,
  });

  final String status;
  final DateTime at;
  final String? note;
  final String? byName;

  factory TimelineEntryModel.fromJson(Map<String, dynamic> json) =>
      TimelineEntryModel(
        status: json['status'] as String,
        at: DateTime.parse(json['at'] as String),
        note: json['note'] as String?,
        byName: json['byName'] as String?,
      );
}

class ProfessionalSnap {
  const ProfessionalSnap({required this.id, required this.name, this.phone, this.ratingAvg});

  final String id;
  final String name;
  final String? phone;
  final double? ratingAvg;

  factory ProfessionalSnap.fromJson(Map<String, dynamic> json) {
    final rating = json['rating'] as Map<String, dynamic>?;
    return ProfessionalSnap(
      id: json['_id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      ratingAvg: (rating?['avg'] as num?)?.toDouble(),
    );
  }
}

class ServiceSnap {
  const ServiceSnap({required this.id, required this.name, this.icon, this.bookingType});

  final String id;
  final String name;
  final String? icon;
  final String? bookingType;

  factory ServiceSnap.fromJson(Map<String, dynamic> json) => ServiceSnap(
        id: json['_id'] as String,
        name: json['name'] as String,
        icon: json['icon'] as String?,
        bookingType: json['bookingType'] as String?,
      );
}

class BookingModel {
  const BookingModel({
    required this.id,
    required this.code,
    required this.status,
    required this.scheduledAt,
    required this.total,
    required this.paymentStatus,
    this.service,
    this.professional,
    this.addressText,
    this.city,
    this.customerNote,
    this.cancelReason,
    this.paymentMode,
    this.timeline = const [],
    this.media = const [],
    this.basePrice = 0,
    this.visitCharge = 0,
    this.taxAmount = 0,
    this.hasReview = false,
  });

  final String id;
  final String code;
  final String status;
  final DateTime scheduledAt;
  final double total;
  final double basePrice;
  final double visitCharge;
  final double taxAmount;
  final String paymentStatus;
  final String? paymentMode;
  final ServiceSnap? service;
  final ProfessionalSnap? professional;
  final String? addressText;
  final String? city;
  final String? customerNote;
  final String? cancelReason;
  final List<TimelineEntryModel> timeline;
  final List<String> media;
  final bool hasReview;

  bool get isActive => ['pending', 'assigned', 'in_progress'].contains(status);
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';

  String get statusLabel => switch (status) {
        'pending' => 'Under review',
        'assigned' => 'Technician assigned',
        'in_progress' => 'In progress',
        'completed' => 'Completed',
        'cancelled' => 'Cancelled',
        _ => status,
      };

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    final svcRaw = json['service'];
    final proRaw = json['professional'];
    return BookingModel(
      id: json['_id'] as String,
      code: json['code'] as String,
      status: json['status'] as String,
      scheduledAt: DateTime.parse(json['scheduledAt'] as String),
      total: (json['total'] as num).toDouble(),
      basePrice: (json['basePrice'] as num? ?? 0).toDouble(),
      visitCharge: (json['visitCharge'] as num? ?? 0).toDouble(),
      taxAmount: (json['taxAmount'] as num? ?? 0).toDouble(),
      paymentStatus: json['paymentStatus'] as String? ?? 'unpaid',
      paymentMode: json['paymentMode'] as String?,
      addressText: json['addressText'] as String?,
      city: json['city'] as String?,
      customerNote: json['customerNote'] as String?,
      cancelReason: json['cancelReason'] as String?,
      hasReview: json['hasReview'] as bool? ?? false,
      media: (json['media'] as List<dynamic>? ?? []).cast<String>(),
      service: svcRaw is Map<String, dynamic> ? ServiceSnap.fromJson(svcRaw) : null,
      professional: proRaw is Map<String, dynamic> ? ProfessionalSnap.fromJson(proRaw) : null,
      timeline: (json['timeline'] as List<dynamic>? ?? [])
          .map((t) => TimelineEntryModel.fromJson(t as Map<String, dynamic>))
          .toList(),
    );
  }
}
