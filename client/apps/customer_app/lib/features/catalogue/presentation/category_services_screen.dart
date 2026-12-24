import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/catalogue_model.dart';
import '../../../data/repositories/catalogue_repository.dart';

class CategoryServicesScreen extends StatefulWidget {
  const CategoryServicesScreen({
    super.key,
    required this.categoryId,
    required this.categoryName,
  });

  final String categoryId;
  final String categoryName;

  @override
  State<CategoryServicesScreen> createState() => _CategoryServicesScreenState();
}

class _CategoryServicesScreenState extends State<CategoryServicesScreen> {
  CategoryModel? _category;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    final result = await context.read<CatalogueRepository>().getCatalogue();
    result.fold(
      (f) => setState(() { _error = f.message; _loading = false; }),
      (categories) {
        final cat = categories.where((c) => c.id == widget.categoryId).firstOrNull;
        setState(() { _category = cat; _loading = false; });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        leading: BackButton(color: Colors.white),
        title: Text(
          widget.categoryName,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : _category == null
                  ? const EmptyView(title: 'Category not found')
                  : _CategoryBody(category: _category!),
    );
  }
}

class _CategoryBody extends StatelessWidget {
  const _CategoryBody({required this.category});
  final CategoryModel category;

  @override
  Widget build(BuildContext context) {
    if (category.subcategories.isEmpty) {
      return const EmptyView(
        title: 'No services yet',
        message: 'Check back soon for services in this category.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: category.subcategories.length,
      itemBuilder: (_, i) =>
          _SubCategorySection(subCategory: category.subcategories[i]),
    );
  }
}

class _SubCategorySection extends StatelessWidget {
  const _SubCategorySection({required this.subCategory});
  final SubCategoryModel subCategory;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sub-category header
          Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                subCategory.name,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          if (subCategory.services.isEmpty)
            const Padding(
              padding: EdgeInsets.only(left: AppSpacing.md),
              child: Text('No services in this sub-category.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 2.6,
              ),
              itemCount: subCategory.services.length,
              itemBuilder: (_, j) =>
                  _ServiceRow(service: subCategory.services[j]),
            ),
        ],
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({required this.service});
  final ServiceModel service;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/service/${service.id}'),
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                _iconFor(service.name),
                color: AppColors.secondary,
                size: 18,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    service.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 2),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: service.isEnquiry
                              ? AppColors.warningTint
                              : AppColors.successTint,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusCircle),
                        ),
                        child: Text(
                          service.isEnquiry ? 'Quote' : 'Fixed price',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: service.isEnquiry
                                ? AppColors.warning
                                : AppColors.success,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right,
                color: AppColors.textHint, size: 16),
          ],
        ),
      ),
    );
  }

  static IconData _iconFor(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('cctv') || lower.contains('camera')) return Icons.videocam_outlined;
    if (lower.contains('biometric') || lower.contains('fingerprint')) return Icons.fingerprint;
    if (lower.contains('network') || lower.contains('wifi') || lower.contains('router')) return Icons.wifi_outlined;
    if (lower.contains('electric') || lower.contains('wiring')) return Icons.bolt_outlined;
    if (lower.contains('plumb') || lower.contains('water')) return Icons.water_drop_outlined;
    if (lower.contains('ac') || lower.contains('air')) return Icons.ac_unit_outlined;
    if (lower.contains('carpent') || lower.contains('wood')) return Icons.handyman_outlined;
    if (lower.contains('paint')) return Icons.format_paint_outlined;
    if (lower.contains('maintenance') || lower.contains('repair')) return Icons.build_outlined;
    if (lower.contains('access') || lower.contains('door')) return Icons.door_front_door_outlined;
    if (lower.contains('cabling') || lower.contains('cable')) return Icons.cable_outlined;
    if (lower.contains('project') || lower.contains('site')) return Icons.engineering_outlined;
    return Icons.build_circle_outlined;
  }
}
