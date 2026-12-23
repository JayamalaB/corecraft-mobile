import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Building blocks shared by the partner app screens (from the V1 mock design).

/// The CoreCraft mark: a white "C" with a smaller orange "c" inside.
class CoreCraftLogo extends StatelessWidget {
  const CoreCraftLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(dimension: size, child: CustomPaint(painter: _LogoPainter()));
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    void arc(Offset center, double radius, double stroke, Color color) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      // Open on the right side, like a "C".
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        math.pi / 4,
        math.pi * 1.5,
        false,
        paint,
      );
    }

    arc(Offset(s * 0.45, s * 0.5), s * 0.36, s * 0.16, Colors.white);
    arc(Offset(s * 0.62, s * 0.5), s * 0.17, s * 0.12, AppColors.accent);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// "CoreCraft" word mark: "Core" in white, "Craft" in orange.
class CoreCraftWordmark extends StatelessWidget {
  const CoreCraftWordmark({super.key, this.fontSize = 34});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.poppins(fontSize: fontSize, fontWeight: FontWeight.w700);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: 'Core', style: style.copyWith(color: Colors.white)),
          TextSpan(text: 'Craft', style: style.copyWith(color: AppColors.accent)),
        ],
      ),
    );
  }
}

/// Small rounded label, e.g. "Partner app", "New job request", "Paid".
class PillTag extends StatelessWidget {
  const PillTag({
    super.key,
    required this.label,
    this.background = AppColors.accent,
    this.foreground = AppColors.primary,
    this.fontSize = 13,
  });

  final String label;
  final Color background;
  final Color foreground;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(fontSize: fontSize, fontWeight: FontWeight.w600, color: foreground),
      ),
    );
  }
}

/// White rounded card with a light border, used for most content blocks.
class PartnerCard extends StatelessWidget {
  const PartnerCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.onTap,
    this.color = AppColors.surface,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.radiusLg - 4);
    return Material(
      color: color,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: AppColors.border),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Section heading in navy Poppins, with an optional action on the right ("All jobs").
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel!,
              style: GoogleFonts.inter(fontWeight: FontWeight.w500, color: AppColors.secondary),
            ),
          ),
      ],
    );
  }
}

/// Square, translucent back button used inside blue headers.
class HeaderBackButton extends StatelessWidget {
  const HeaderBackButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: const SizedBox.square(
          dimension: 44,
          child: Icon(Icons.chevron_left, color: Colors.white),
        ),
      ),
    );
  }
}

/// Blue header with back button, title, subtitle and optional step bars
/// ("Join CoreCraft · Step 1 of 4"). [trailing] sits on the right (e.g. a timer).
class StepHeader extends StatelessWidget {
  const StepHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.totalSteps = 0,
    this.currentStep = 0,
    this.stepLabels,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final int totalSteps;
  final int currentStep;
  final List<String>? stepLabels;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.secondary,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md + 4,
        MediaQuery.paddingOf(context).top + AppSpacing.md,
        AppSpacing.md + 4,
        AppSpacing.md + 4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (onBack != null) ...[
                HeaderBackButton(onPressed: onBack!),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withValues(alpha: 0.85)),
                      ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          if (totalSteps > 0) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (var i = 0; i < totalSteps; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: i < currentStep
                                ? AppColors.accent
                                : Colors.white.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        if (stepLabels != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            stepLabels![i],
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: i < currentStep ? 1 : 0.8),
                              fontWeight: i == currentStep - 1 ? FontWeight.w700 : FontWeight.w400,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// White bar fixed at the bottom holding the main action ("Next: KYC documents").
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md + 4,
        AppSpacing.md,
        AppSpacing.md + 4,
        AppSpacing.md + MediaQuery.paddingOf(context).bottom,
      ),
      child: child,
    );
  }
}

/// Large filled button. [orange] = accent style used for final actions
/// ("Submit for verification", "Mark job completed"); otherwise navy.
class PartnerButton extends StatelessWidget {
  const PartnerButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.orange = false,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool orange;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final background = orange ? AppColors.accent : AppColors.primary;
    final foreground = orange ? AppColors.primary : Colors.white;
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: background.withValues(alpha: 0.6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
          textStyle: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        child: isLoading
            ? SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: foreground),
              )
            : Text(label),
      ),
    );
  }
}

/// Indian-rupee format with thousands separators: 8400 → "₹8,400", 1475000 → "₹14,75,000".
String formatRupees(num amount) {
  final digits = amount.round().toString();
  if (digits.length <= 3) return '₹$digits';
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '₹${groups.join(',')},$last3';
}
