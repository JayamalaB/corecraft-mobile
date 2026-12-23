import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../shared/widgets/partner_ui.dart';

/// True when a step screen was opened from Profile to edit (`?from=profile`),
/// not as part of first-time registration.
bool isEditingFromProfile(BuildContext context) =>
    GoRouterState.of(context).uri.queryParameters['from'] == 'profile';

/// Layout shared by the 4 registration steps: blue step header, scrolling body,
/// and the main button fixed at the bottom.
///
/// When opened from Profile ([isEditingFromProfile]) the step bars are hidden,
/// [editTitle] is shown and the button reads "Save changes".
class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    super.key,
    required this.step,
    required this.title,
    required this.subtitle,
    required this.editTitle,
    required this.children,
    required this.buttonLabel,
    required this.onContinue,
    this.orangeButton = false,
    this.onSave,
    this.saving = false,
  });

  final int step;
  final String title;
  final String subtitle;
  final String editTitle;
  final List<Widget> children;
  final String buttonLabel;

  /// null keeps the button disabled (e.g. a required field is empty).
  final VoidCallback? onContinue;
  final bool orangeButton;

  /// When editing from Profile: saves to the server and returns an error message, or null
  /// when it worked. Without it, "Save changes" only closes the screen (not saved yet).
  final Future<String?> Function()? onSave;

  /// True while [onSave] is running (the button shows "Saving…").
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final editing = isEditingFromProfile(context);
    final canGoBack = context.canPop();
    return Scaffold(
      body: Column(
        children: [
          StepHeader(
            title: editing ? editTitle : title,
            subtitle: editing ? null : subtitle,
            onBack: canGoBack ? () => context.pop() : null,
            totalSteps: editing ? 0 : 4,
            currentStep: step,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              children: children,
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: PartnerButton(
          label: editing ? (saving ? 'Saving…' : 'Save changes') : buttonLabel,
          orange: orangeButton && !editing,
          onPressed: onContinue == null || saving
              ? null
              : () async {
                  if (!editing) {
                    onContinue!();
                    return;
                  }
                  final messenger = ScaffoldMessenger.of(context);
                  final router = GoRouter.of(context);
                  // TODO(phase-1): the other steps save to the server too.
                  final error = onSave == null ? null : await onSave!();
                  messenger.showSnackBar(SnackBar(content: Text(error ?? 'Changes saved')));
                  if (error == null && router.canPop()) router.pop();
                },
        ),
      ),
    );
  }
}

/// Bold label above a field or group ("Full name", "I am joining as").
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.optional = false});

  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      child: Text.rich(
        TextSpan(
          text: text,
          style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          children: [
            if (optional)
              TextSpan(
                text: ' (optional)',
                style: GoogleFonts.inter(fontWeight: FontWeight.w400, color: AppColors.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}

/// Rounded chip that toggles on tap, with a ✓ when selected (skills, areas).
class ToggleChip extends StatelessWidget {
  const ToggleChip({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primaryTint : AppColors.surface,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? AppColors.secondary : AppColors.border, width: selected ? 1.5 : 1),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            selected ? '✓ $label' : label,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? AppColors.secondary : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
