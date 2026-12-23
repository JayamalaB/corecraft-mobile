import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../my_profile/my_profile_store.dart';
import '../../registration/domain/registration_draft.dart';
import '../../registration/presentation/widgets/onboarding_scaffold.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Fri, 25 Dec"
String _formatDate(DateTime d) => '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

/// "09:00" → 09:00; null when the text is not a 24-hour time.
TimeOfDay? _parseTime(String? text) {
  final parts = text?.split(':');
  if (parts == null || parts.length != 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null || hour > 23 || minute > 59) return null;
  return TimeOfDay(hour: hour, minute: minute);
}

/// 9:05 → "09:05" (the admin panel's format).
String _formatTime(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Registration step 4 of 4 (mock page 5): online switch, working days and hours, leave dates.
///
/// Opened from Profile (`?from=profile`) it edits the partner's real record: it starts
/// with the stored days and hours and "Save changes" saves them (PUT /professional/availability).
class AvailabilityScreen extends StatefulWidget {
  const AvailabilityScreen({super.key});

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  final MyProfileStore _profileStore = getIt<MyProfileStore>();
  bool _prefilled = false;

  /// Copies the stored availability into the form once (no listeners are notified,
  /// because this runs during build).
  void _prefillFrom(MyProfile me, RegistrationDraft draft) {
    _prefilled = true;
    draft.isOnline = me.isAvailable ?? draft.isOnline;
    if (me.workingDays.isNotEmpty) {
      draft.workingDays
        ..clear()
        ..addAll([for (final d in me.workingDays) _weekdays.indexOf(d) + 1].where((n) => n > 0));
    }
    draft.workFrom = _parseTime(me.workingFrom) ?? draft.workFrom;
    draft.workTo = _parseTime(me.workingTo) ?? draft.workTo;
  }

  Future<String?> _save(RegistrationDraft draft) {
    if (_formatTime(draft.workFrom).compareTo(_formatTime(draft.workTo)) >= 0) {
      return Future.value('Working hours: "From" must be before "To".');
    }
    return _profileStore.saveAvailability(
      isAvailable: draft.isOnline,
      workingDays: [for (var day = 1; day <= 7; day++) if (draft.workingDays.contains(day)) _weekdays[day - 1]],
      workingFrom: _formatTime(draft.workFrom),
      workingTo: _formatTime(draft.workTo),
    );
  }

  Future<void> _pickTime(BuildContext context, RegistrationDraft draft, {required bool from}) async {
    final picked = await showTimePicker(context: context, initialTime: from ? draft.workFrom : draft.workTo);
    if (picked == null) return;
    draft.update(() => from ? draft.workFrom = picked : draft.workTo = picked);
  }

  Future<void> _addLeave(BuildContext context, RegistrationDraft draft) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      initialDate: today.add(const Duration(days: 1)),
      helpText: 'Pick a leave day',
    );
    if (picked == null || draft.leaveDates.any((d) => DateUtils.isSameDay(d, picked))) return;
    draft.update(() => draft.leaveDates
      ..add(picked)
      ..sort());
  }

  Future<void> _submit(BuildContext context) async {
    // TODO(phase-1): send the whole draft to the server (profile, KYC, skills, availability).
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.verified_outlined, color: AppColors.success, size: 48),
        title: const Text('Submitted for verification'),
        content: const Text(
          'Thanks! Our team will check your documents, usually within 24 hours. '
          'You will start receiving jobs once you are verified.',
          textAlign: TextAlign.center,
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Go to home'),
          ),
        ],
      ),
    );
    if (context.mounted) context.go('/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    final draft = getIt<RegistrationDraft>();
    final localizations = MaterialLocalizations.of(context);
    final me = _profileStore.profile;
    // Editing the real record (from Profile) — not first-time registration.
    final liveEdit = isEditingFromProfile(context) && me != null;
    if (liveEdit && !_prefilled) _prefillFrom(me, draft);
    return ListenableBuilder(
      listenable: Listenable.merge([draft, _profileStore]),
      builder: (context, _) => OnboardingScaffold(
        onSave: liveEdit ? () => _save(draft) : null,
        saving: _profileStore.savingAvailability,
        step: 4,
        title: 'Availability',
        subtitle: 'Step 4 of 4',
        editTitle: 'Availability',
        buttonLabel: 'Submit for verification',
        orangeButton: true,
        onContinue: draft.workingDays.isEmpty ? null : () => _submit(context),
        children: [
          PartnerCard(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Available for new jobs',
                        style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        draft.isOnline ? "You're online" : "You're offline",
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: draft.isOnline ? AppColors.success : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: draft.isOnline,
                  activeTrackColor: AppColors.success,
                  activeThumbColor: Colors.white,
                  onChanged: (value) => draft.update(() => draft.isOnline = value),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          const FieldLabel('Working days'),
          Row(
            children: [
              for (var day = 1; day <= 7; day++) ...[
                if (day > 1) const SizedBox(width: 6),
                Expanded(
                  child: _DayToggle(
                    label: _weekdays[day - 1],
                    selected: draft.workingDays.contains(day),
                    onTap: () => draft.update(() {
                      if (!draft.workingDays.remove(day)) draft.workingDays.add(day);
                    }),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          const FieldLabel('Working hours'),
          Row(
            children: [
              Expanded(
                child: _TimeBox(
                  label: 'From',
                  value: localizations.formatTimeOfDay(draft.workFrom),
                  onTap: () => _pickTime(context, draft, from: true),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: _TimeBox(
                  label: 'To',
                  value: localizations.formatTimeOfDay(draft.workTo),
                  onTap: () => _pickTime(context, draft, from: false),
                ),
              ),
            ],
          ),
          // TODO(leave): the database has no leave-days field yet (to agree with the admin team),
          // so leave dates are only part of first-time registration for now.
          if (!liveEdit) ...[
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Leave dates',
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
              ),
              TextButton(
                onPressed: () => _addLeave(context, draft),
                child: Text(
                  '+ Add leave',
                  style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.secondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          if (draft.leaveDates.isEmpty)
            Text('No leave planned.', style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary))
          else
            for (final date in draft.leaveDates) ...[
              PartnerCard(
                padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 20, color: Color(0xFFB45309)),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        '${_formatDate(date)} · Full day',
                        style: GoogleFonts.inter(fontSize: 15, color: AppColors.textPrimary),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.close, color: AppColors.textSecondary),
                      onPressed: () => draft.update(() => draft.leaveDates.remove(date)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        ],
      ),
    );
  }
}

class _DayToggle extends StatelessWidget {
  const _DayToggle({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.radiusMd);
    return Material(
      color: selected ? AppColors.secondary : AppColors.surface,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: selected ? AppColors.secondary : AppColors.border),
          ),
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PartnerCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(
            value,
            style: GoogleFonts.inter(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}
