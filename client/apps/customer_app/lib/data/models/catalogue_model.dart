class BannerModel {
  const BannerModel({
    required this.id,
    required this.imageUrl,
    this.title,
    this.link,
  });

  final String id;
  final String imageUrl;
  final String? title;
  final String? link;

  factory BannerModel.fromJson(Map<String, dynamic> json) => BannerModel(
        id: json['_id'] as String,
        imageUrl: json['imageUrl'] as String,
        title: json['title'] as String?,
        link: json['link'] as String?,
      );
}

class SubCategoryModel {
  const SubCategoryModel({
    required this.id,
    required this.name,
    this.services = const [],
  });

  final String id;
  final String name;
  final List<ServiceModel> services;

  factory SubCategoryModel.fromJson(
    Map<String, dynamic> json, {
    required String categoryId,
    required String categoryName,
  }) {
    final raw = json['services'] as List<dynamic>? ?? [];
    return SubCategoryModel(
      id: json['_id'] as String,
      name: json['name'] as String,
      services: raw
          .map((s) => ServiceModel.fromJsonWithCategory(
                s as Map<String, dynamic>,
                categoryId: categoryId,
                categoryName: categoryName,
              ))
          .toList(),
    );
  }
}

class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    this.icon,
    this.image,
    this.subcategories = const [],
  });

  final String id;
  final String name;
  final String? icon;
  final String? image;
  final List<SubCategoryModel> subcategories;

  /// All services flattened across subcategories
  List<ServiceModel> get services =>
      subcategories.expand((s) => s.services).toList();

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final id = json['_id'] as String;
    final name = json['name'] as String;
    final subcatRaw = json['subcategories'] as List<dynamic>? ?? [];
    return CategoryModel(
      id: id,
      name: name,
      icon: json['icon'] as String?,
      image: json['image'] as String?,
      subcategories: subcatRaw
          .map((s) => SubCategoryModel.fromJson(
                s as Map<String, dynamic>,
                categoryId: id,
                categoryName: name,
              ))
          .toList(),
    );
  }
}

class ServiceModel {
  const ServiceModel({
    required this.id,
    required this.name,
    required this.bookingType,
    this.description,
    this.icon,
    this.image,
    this.categoryId,
    this.categoryName,
  });

  final String id;
  final String name;
  final String bookingType; // 'direct' | 'enquiry'
  final String? description;
  final String? icon;
  final String? image;
  final String? categoryId;
  final String? categoryName;

  bool get isEnquiry => bookingType == 'enquiry';

  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    final cat = json['category'];
    return ServiceModel(
      id: json['_id'] as String,
      name: json['name'] as String,
      bookingType: json['bookingType'] as String? ?? 'direct',
      description: json['description'] as String?,
      icon: json['icon'] as String?,
      image: json['image'] as String?,
      categoryId: cat is Map ? cat['_id'] as String? : cat as String?,
      categoryName: cat is Map ? cat['name'] as String? : null,
    );
  }

  factory ServiceModel.fromJsonWithCategory(
    Map<String, dynamic> json, {
    required String categoryId,
    required String categoryName,
  }) {
    return ServiceModel(
      id: json['_id'] as String,
      name: json['name'] as String,
      bookingType: json['bookingType'] as String? ?? 'direct',
      description: json['description'] as String?,
      icon: json['icon'] as String?,
      image: json['image'] as String?,
      categoryId: categoryId,
      categoryName: categoryName,
    );
  }
}

class ServiceAreaModel {
  const ServiceAreaModel({
    required this.id,
    required this.city,
    required this.state,
    this.zones = const [],
  });

  final String id;
  final String city;
  final String state;
  final List<String> zones;

  factory ServiceAreaModel.fromJson(Map<String, dynamic> json) => ServiceAreaModel(
        id: json['_id'] as String,
        city: json['city'] as String,
        state: json['state'] as String? ?? '',
        zones: (json['zones'] as List<dynamic>? ?? [])
            .map((z) => (z as Map<String, dynamic>)['name'] as String)
            .toList(),
      );
}
