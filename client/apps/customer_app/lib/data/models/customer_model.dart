class AddressModel {
  const AddressModel({
    required this.id,
    required this.label,
    required this.line1,
    this.landmark,
    this.area,
    this.city,
    this.pincode,
    this.isDefault = false,
  });

  final String id;
  final String label;
  final String line1;
  final String? landmark;
  final String? area;
  final String? city;
  final String? pincode;
  final bool isDefault;

  String get displayText {
    final parts = [line1, if (landmark != null) landmark!, if (area != null) area!, if (city != null) city!];
    return parts.join(', ');
  }

  factory AddressModel.fromJson(Map<String, dynamic> json) => AddressModel(
        id: json['_id'] as String,
        label: json['label'] as String? ?? 'Home',
        line1: json['line1'] as String,
        landmark: json['landmark'] as String?,
        area: json['area'] as String?,
        city: json['city'] as String?,
        pincode: json['pincode'] as String?,
        isDefault: json['isDefault'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'label': label,
        'line1': line1,
        if (landmark != null) 'landmark': landmark,
        if (area != null) 'area': area,
        if (city != null) 'city': city,
        if (pincode != null) 'pincode': pincode,
        'isDefault': isDefault,
      };
}

class CustomerModel {
  const CustomerModel({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    this.addresses = const [],
    this.lastLoginAt,
  });

  final String id;
  final String name;
  final String phone;
  final String? email;
  final List<AddressModel> addresses;
  final DateTime? lastLoginAt;

  AddressModel? get defaultAddress =>
      addresses.where((a) => a.isDefault).firstOrNull ?? addresses.firstOrNull;

  factory CustomerModel.fromJson(Map<String, dynamic> json) => CustomerModel(
        id: json['_id'] as String,
        name: json['name'] as String,
        phone: json['phone'] as String,
        email: json['email'] as String?,
        addresses: (json['addresses'] as List<dynamic>? ?? [])
            .map((a) => AddressModel.fromJson(a as Map<String, dynamic>))
            .toList(),
        lastLoginAt: json['lastLoginAt'] != null
            ? DateTime.tryParse(json['lastLoginAt'] as String)
            : null,
      );
}
