class LineItemModel {
  const LineItemModel({required this.name, required this.qty, required this.unitPrice, required this.total});
  final String name;
  final int qty;
  final double unitPrice;
  final double total;

  factory LineItemModel.fromJson(Map<String, dynamic> json) => LineItemModel(
        name: json['name'] as String,
        qty: (json['qty'] as num? ?? 1).toInt(),
        unitPrice: (json['unitPrice'] as num? ?? 0).toDouble(),
        total: (json['total'] as num? ?? 0).toDouble(),
      );
}

class QuoteModel {
  const QuoteModel({
    required this.id,
    required this.amount,
    required this.customerStatus,
    this.message,
    this.etaDays,
    this.teamNote,
    this.discount = 0,
    this.lineItems = const [],
    this.professionalName,
    this.validTill,
  });

  final String id;
  final double amount;
  final String customerStatus; // pending | approved | rejected | revision_requested
  final String? message;
  final int? etaDays;
  final String? teamNote;
  final double discount;
  final List<LineItemModel> lineItems;
  final String? professionalName;
  final DateTime? validTill;

  bool get isPending => customerStatus == 'pending';

  factory QuoteModel.fromJson(Map<String, dynamic> json) {
    final pro = json['professional'];
    return QuoteModel(
      id: json['_id'] as String,
      amount: (json['amount'] as num? ?? 0).toDouble(),
      customerStatus: json['customerStatus'] as String? ?? 'pending',
      message: json['message'] as String?,
      etaDays: (json['etaDays'] as num?)?.toInt(),
      teamNote: json['teamNote'] as String?,
      discount: (json['discount'] as num? ?? 0).toDouble(),
      lineItems: (json['lineItems'] as List<dynamic>? ?? [])
          .map((e) => LineItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      professionalName: pro is Map ? pro['name'] as String? : null,
      validTill: json['validTill'] != null ? DateTime.tryParse(json['validTill'] as String) : null,
    );
  }
}

class EnquiryModel {
  const EnquiryModel({
    required this.id,
    required this.code,
    required this.status,
    required this.title,
    this.description,
    this.serviceName,
    this.serviceId,
    this.scheduledAt,
    this.addressText,
    this.propertyType,
    this.quotes = const [],
    this.media = const [],
    this.createdAt,
  });

  final String id;
  final String code;
  final String status; // open | quoted | accepted | closed
  final String title;
  final String? description;
  final String? serviceName;
  final String? serviceId;
  final DateTime? scheduledAt;
  final String? addressText;
  final String? propertyType;
  final List<QuoteModel> quotes;
  final List<String> media;
  final DateTime? createdAt;

  String get statusLabel => switch (status) {
        'open' => 'Awaiting quotes',
        'quoted' => 'Quotes received',
        'accepted' => 'Quote accepted',
        'closed' => 'Closed',
        _ => status,
      };

  QuoteModel? get approvedQuote =>
      quotes.where((q) => q.customerStatus == 'approved').firstOrNull;

  List<QuoteModel> get pendingQuotes =>
      quotes.where((q) => q.isPending).toList();

  factory EnquiryModel.fromJson(Map<String, dynamic> json) {
    final svc = json['service'];
    return EnquiryModel(
      id: json['_id'] as String,
      code: json['code'] as String? ?? '',
      status: json['status'] as String? ?? 'open',
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      serviceName: svc is Map ? svc['name'] as String? : null,
      serviceId: svc is Map ? svc['_id'] as String? : svc as String?,
      scheduledAt: json['scheduledAt'] != null ? DateTime.tryParse(json['scheduledAt'] as String) : null,
      addressText: json['addressText'] as String?,
      propertyType: json['propertyType'] as String?,
      quotes: (json['quotes'] as List<dynamic>? ?? [])
          .map((q) => QuoteModel.fromJson(q as Map<String, dynamic>))
          .toList(),
      media: (json['media'] as List<dynamic>? ?? []).cast<String>(),
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt'] as String) : null,
    );
  }
}
