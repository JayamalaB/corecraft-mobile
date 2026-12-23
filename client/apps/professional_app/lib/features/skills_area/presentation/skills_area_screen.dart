import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../registration/data/registration_demo_data.dart';
import '../../registration/domain/registration_draft.dart';
import '../../registration/presentation/widgets/onboarding_scaffold.dart';

/// Registration step 3 of 4 (mock page 4): skills, experience and service area.
class SkillsAreaScreen extends StatelessWidget {
  const SkillsAreaScreen({super.key});

  Future<void> _addArea(BuildContext context, RegistrationDraft draft) async {
    final available = demoServiceAreas.where((a) => !draft.serviceAreas.contains(a)).toList();
    if (available.isEmpty) return;
    final area = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Add a service area',
                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primary),
              ),
            ),
            for (final a in available)
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(a),
                onTap: () => Navigator.pop(sheetContext, a),
              ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
    if (area != null) draft.update(() => draft.serviceAreas.add(area));
  }

  @override
  Widget build(BuildContext context) {
    final draft = getIt<RegistrationDraft>();
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) => OnboardingScaffold(
        step: 3,
        title: 'Skills and service area',
        subtitle: 'Step 3 of 4',
        editTitle: 'Skills and service area',
        buttonLabel: 'Next: Availability',
        onContinue: draft.skillIds.isEmpty || draft.serviceAreas.isEmpty
            ? null
            : () => context.push('/availability'),
        children: [
          for (final group in demoSkillGroups) ...[
            FieldLabel(group.title),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final skill in group.skills)
                  ToggleChip(
                    label: skill.label,
                    selected: draft.skillIds.contains(skill.id),
                    onTap: () => draft.update(() {
                      if (!draft.skillIds.remove(skill.id)) draft.skillIds.add(skill.id);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md + 4),
          ],
          PartnerCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Years of experience',
                    style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                ),
                _StepperButton(
                  icon: Icons.remove,
                  onTap: draft.experienceYears > 0 ? () => draft.update(() => draft.experienceYears--) : null,
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    '${draft.experienceYears}',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                ),
                _StepperButton(
                  icon: Icons.add,
                  onTap: draft.experienceYears < 50 ? () => draft.update(() => draft.experienceYears++) : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PartnerCard(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Service area',
                        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                    ),
                    Text('Base: ${draft.city}', style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm + 4),
                Row(
                  children: [
                    Expanded(
                      child: Text('Travel up to', style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary)),
                    ),
                    Text(
                      '${draft.travelKm.round()} km',
                      style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppColors.secondary,
                    inactiveTrackColor: AppColors.border,
                    thumbColor: AppColors.secondary,
                    trackHeight: 6,
                    overlayShape: SliderComponentShape.noOverlay,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Slider(
                      value: draft.travelKm,
                      min: 5,
                      max: 50,
                      divisions: 9,
                      onChanged: (value) => draft.update(() => draft.travelKm = value),
                    ),
                  ),
                ),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final area in draft.serviceAreas)
                      InputChip(
                        label: Text(area),
                        labelStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.secondary),
                        backgroundColor: AppColors.primaryTint,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        deleteIconColor: AppColors.secondary,
                        onDeleted: draft.serviceAreas.length > 1
                            ? () => draft.update(() => draft.serviceAreas.remove(area))
                            : null,
                      ),
                    ActionChip(
                      label: const Text('+ Add area'),
                      labelStyle: GoogleFonts.inter(fontSize: 14, color: AppColors.secondary),
                      backgroundColor: AppColors.surface,
                      side: const BorderSide(color: AppColors.secondary),
                      shape: const StadiumBorder(),
                      onPressed: () => _addArea(context, draft),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primaryTint,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: SizedBox.square(
          dimension: 44,
          child: Icon(icon, color: onTap == null ? AppColors.textHint : AppColors.secondary),
        ),
      ),
    );
  }
}
