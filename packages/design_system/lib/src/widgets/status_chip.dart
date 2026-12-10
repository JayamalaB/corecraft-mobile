import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

enum StatusChipVariant { success, warning, error, info }

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.variant});

  final String label;
  final StatusChipVariant variant;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (variant) {
      StatusChipVariant.success => (AppColors.successTint, AppColors.success),
      StatusChipVariant.warning => (AppColors.warningTint, AppColors.warning),
      StatusChipVariant.error => (AppColors.errorTint, AppColors.error),
      StatusChipVariant.info => (AppColors.infoTint, AppColors.info),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
