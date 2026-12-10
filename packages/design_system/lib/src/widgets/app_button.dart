import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

enum AppButtonVariant { primary, secondary, outline }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.icon,
    this.minimumWidth,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final IconData? icon;
  final double? minimumWidth;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = isLoading ? null : onPressed;

    return switch (variant) {
      AppButtonVariant.primary => _PrimaryButton(
          label: label,
          onPressed: effectiveOnPressed,
          isLoading: isLoading,
          icon: icon,
          minimumWidth: minimumWidth,
        ),
      AppButtonVariant.secondary => _SecondaryButton(
          label: label,
          onPressed: effectiveOnPressed,
          isLoading: isLoading,
          icon: icon,
          minimumWidth: minimumWidth,
        ),
      AppButtonVariant.outline => _OutlineButton(
          label: label,
          onPressed: effectiveOnPressed,
          isLoading: isLoading,
          icon: icon,
          minimumWidth: minimumWidth,
        ),
    };
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.onPressed,
    required this.isLoading,
    this.icon,
    this.minimumWidth,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final double? minimumWidth;

  @override
  Widget build(BuildContext context) {
    final child = _ButtonContent(label: label, isLoading: isLoading, icon: icon);
    return ElevatedButton(
      onPressed: onPressed,
      style: Theme.of(context).elevatedButtonTheme.style?.copyWith(
            minimumSize: WidgetStatePropertyAll(
              Size(minimumWidth ?? double.infinity, 52),
            ),
          ),
      child: child,
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({
    required this.label,
    required this.onPressed,
    required this.isLoading,
    this.icon,
    this.minimumWidth,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final double? minimumWidth;

  @override
  Widget build(BuildContext context) {
    final child = _ButtonContent(label: label, isLoading: isLoading, icon: icon);
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryTint,
        foregroundColor: AppColors.primary,
        minimumSize: Size(minimumWidth ?? double.infinity, 52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
      ),
      child: child,
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.label,
    required this.onPressed,
    required this.isLoading,
    this.icon,
    this.minimumWidth,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final double? minimumWidth;

  @override
  Widget build(BuildContext context) {
    final child = _ButtonContent(label: label, isLoading: isLoading, icon: icon);
    return OutlinedButton(
      onPressed: onPressed,
      style: Theme.of(context).outlinedButtonTheme.style?.copyWith(
            minimumSize: WidgetStatePropertyAll(
              Size(minimumWidth ?? double.infinity, 52),
            ),
          ),
      child: child,
    );
  }
}

class _ButtonContent extends StatelessWidget {
  const _ButtonContent({
    required this.label,
    required this.isLoading,
    this.icon,
  });

  final String label;
  final bool isLoading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
      );
    }
    if (icon != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: AppSpacing.sm),
          Text(label),
        ],
      );
    }
    return Text(label);
  }
}
