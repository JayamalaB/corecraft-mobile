import 'dart:async';

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/di.dart';
import '../../shared/widgets/partner_ui.dart';
import '../account/account_gate.dart';
import '../my_profile/my_profile_store.dart';
import '../registration/presentation/widgets/onboarding_scaffold.dart' show FieldLabel, ToggleChip;
import 'join_store.dart';

/// Joining CoreCraft as a partner, after the OTP login: 2 short steps (TL guide: "limited
/// screens, short forms"), then the record waits for the CoreCraft team's approval.
class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key, this.store});

  /// For tests; the app makes its own.
  final JoinStore? store;

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  late final JoinStore _store = widget.store ?? JoinStore(getIt<Dio>());
  int _step = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_store.options == null) unawaited(_store.loadOptions());
      if (widget.store != null) return;
      // Already a partner (chose "Join" by mistake)? Go to their account instead.
      final router = GoRouter.of(context);
      final me = getIt<MyProfileStore>();
      await me.load();
      if (me.profile != null && mounted) router.go('/dashboard');
    });
  }

  @override
  void dispose() {
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  /// "+919003122456" → "+91 90031 22456".
  String _verifiedPhone() {
    final state = context.read<AuthBloc>().state;
    final phone = state is AuthAuthenticated ? state.user.phoneNumber : '';
    if (phone.length != 13) return phone;
    return '+91 ${phone.substring(3, 8)} ${phone.substring(8)}';
  }

  void _next() {
    final problem = _store.aboutYouProblem;
    if (problem != null) {
      _store.update(() => _store.errorMessage = problem);
      return;
    }
    setState(() => _step = 2);
  }

  Future<void> _submit() async {
    final router = GoRouter.of(context);
    if (!await _store.submit()) return;
    // The new record is "pending": Home shows "Your account is under review".
    await getIt<MyProfileStore>().load(force: true);
    router.go('/dashboard');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final options = _store.options;
        if (options == null) {
          return _LoadView(
            failed: _store.stage == JoinStage.loadFailed,
            message: _store.errorMessage,
            onRetry: _store.loadOptions,
          );
        }
        final sending = _store.stage == JoinStage.submitting || _store.stage == JoinStage.done;
        return PopScope(
          // Android back on step 2 goes to step 1, not out of the form.
          canPop: _step == 1,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(() => _step = 1);
          },
          child: Scaffold(
            body: Column(
              children: [
                StepHeader(
                  title: 'Join CoreCraft',
                  subtitle: _step == 1 ? 'Step 1 of 2 · About you' : 'Step 2 of 2 · Work hours and ID',
                  onBack: _step == 2
                      ? () => setState(() => _step = 1)
                      : (context.canPop() ? () => context.pop() : null),
                  totalSteps: 2,
                  currentStep: _step,
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    children: _step == 1
                        ? _aboutYou(options)
                        : _workAndId(context, options),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: BottomActionBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_store.errorMessage != null) ...[
                    Text(
                      _store.errorMessage!,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 14, color: AppColors.error),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  if (_store.alreadyRegistered)
                    PartnerButton(label: 'Go to my account', onPressed: () => context.go('/dashboard'))
                  else if (_step == 1)
                    PartnerButton(label: 'Next: Work hours and ID', onPressed: _next)
                  else
                    PartnerButton(
                      label: sending ? 'Sending…' : 'Submit for approval',
                      orange: true,
                      onPressed: sending ? null : _submit,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _aboutYou(JoinOptions options) {
    return [
      const FieldLabel('Full name'),
      TextFormField(
        initialValue: _store.name,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        decoration: const InputDecoration(hintText: 'e.g. Ravi Kumar'),
        onChanged: (v) => _store.update(() => _store.name = v),
      ),
      const SizedBox(height: AppSpacing.lg - 4),
      const FieldLabel('Mobile number'),
      TextFormField(
        enabled: false,
        initialValue: _verifiedPhone(),
        style: GoogleFonts.inter(fontSize: 16, color: AppColors.textPrimary),
        decoration: InputDecoration(
          fillColor: AppColors.background,
          suffixIcon: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Text(
              'Verified',
              style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.success),
            ),
          ),
          suffixIconConstraints: const BoxConstraints(minHeight: 0, minWidth: 0),
        ),
      ),
      const SizedBox(height: AppSpacing.lg - 4),
      const FieldLabel('Email', optional: true),
      TextFormField(
        initialValue: _store.email,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        decoration: const InputDecoration(hintText: 'name@example.com'),
        onChanged: (v) => _store.update(() => _store.email = v),
      ),
      const SizedBox(height: AppSpacing.lg - 4),
      const FieldLabel('City'),
      if (options.cities.isEmpty)
        const _Note('No cities are open yet. Please contact the CoreCraft team.')
      else
        DropdownButtonFormField<String>(
          initialValue: _store.city,
          hint: const Text('Pick your city'),
          icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textSecondary),
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          items: [for (final c in options.cities) DropdownMenuItem(value: c, child: Text(c))],
          onChanged: (v) => _store.update(() => _store.city = v),
        ),
      const SizedBox(height: AppSpacing.lg - 4),
      const FieldLabel('Years of experience'),
      YearsStepper(
        value: _store.experienceYears,
        onChanged: (v) => _store.update(() => _store.experienceYears = v),
      ),
      const SizedBox(height: AppSpacing.lg - 4),
      const FieldLabel('Your skills'),
      if (options.skills.isEmpty)
        const _Note('No skills are open yet. Please contact the CoreCraft team.')
      else
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final s in options.skills)
              ToggleChip(
                label: s.name,
                selected: _store.skillIds.contains(s.id),
                onTap: () => _store.update(() {
                  if (!_store.skillIds.remove(s.id)) _store.skillIds.add(s.id);
                }),
              ),
          ],
        ),
      const SizedBox(height: AppSpacing.lg - 4),
      const FieldLabel('About your work', optional: true),
      TextFormField(
        initialValue: _store.bio,
        maxLines: 3,
        maxLength: 500,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'e.g. 6 years of CCTV fitting for homes and shops'),
        onChanged: (v) => _store.update(() => _store.bio = v),
      ),
    ];
  }

  List<Widget> _workAndId(BuildContext context, JoinOptions options) {
    final localizations = MaterialLocalizations.of(context);
    String shown(String hhmm) => localizations.formatTimeOfDay(_toTime(hhmm));
    Future<void> pick({required bool from}) async {
      final picked = await showTimePicker(
        context: context,
        initialTime: _toTime(from ? _store.workingFrom : _store.workingTo),
      );
      if (picked == null) return;
      final value = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      _store.update(() => from ? _store.workingFrom = value : _store.workingTo = value);
    }

    final usedTypes = _store.documents.map((d) => d.type).toSet();
    return [
      const FieldLabel('Working days'),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final day in kWeekdays)
            ToggleChip(
              label: day,
              selected: _store.workingDays.contains(day),
              onTap: () => _store.update(() {
                if (!_store.workingDays.remove(day)) _store.workingDays.add(day);
              }),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.lg - 4),
      const FieldLabel('Working hours'),
      Row(
        children: [
          Expanded(child: _TimeBox(label: 'From', value: shown(_store.workingFrom), onTap: () => pick(from: true))),
          const SizedBox(width: AppSpacing.sm + 4),
          Expanded(child: _TimeBox(label: 'Until', value: shown(_store.workingTo), onTap: () => pick(from: false))),
        ],
      ),
      const SizedBox(height: AppSpacing.lg),
      const FieldLabel('ID documents'),
      const _Note(
        'Our team checks your documents before you start getting jobs. '
        'Type the number as it is on the card. On the next screen you can add a photo of each document.',
      ),
      const SizedBox(height: AppSpacing.md),
      for (final doc in _store.documents)
        Padding(
          key: ObjectKey(doc),
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: PartnerCard(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: doc.type,
                        isExpanded: true,
                        icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textSecondary),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        items: [
                          for (final t in options.documentTypes)
                            if (t.type == doc.type || !usedTypes.contains(t.type))
                              DropdownMenuItem(value: t.type, child: Text(t.label)),
                        ],
                        onChanged: (v) => _store.update(() => doc.type = v ?? doc.type),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.close, color: AppColors.textSecondary),
                      onPressed: () => _store.update(() => _store.documents.remove(doc)),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextFormField(
                    initialValue: doc.number,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [LengthLimitingTextInputFormatter(40)],
                    decoration: const InputDecoration(hintText: 'Document number'),
                    onChanged: (v) => _store.update(() => doc.number = v),
                  ),
                ),
              ],
            ),
          ),
        ),
      if (_store.documents.length < 6 && usedTypes.length < options.documentTypes.length)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.add),
            label: Text(_store.documents.isEmpty ? 'Add an ID document' : 'Add another document'),
            onPressed: () => _store.update(() {
              final free = options.documentTypes.firstWhere((t) => !usedTypes.contains(t.type));
              _store.documents.add(JoinDocument(type: free.type));
            }),
          ),
        ),
    ];
  }
}

TimeOfDay _toTime(String hhmm) {
  final parts = hhmm.split(':');
  return TimeOfDay(hour: int.tryParse(parts[0]) ?? 9, minute: int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0);
}

/// While the form's lists load, or when they could not be loaded.
class _LoadView extends StatelessWidget {
  const _LoadView({required this.failed, required this.message, required this.onRetry});

  final bool failed;
  final String? message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const StepHeader(title: 'Join CoreCraft', subtitle: 'Step 1 of 2 · About you', totalSteps: 2, currentStep: 1),
          Expanded(
            child: Center(
              child: !failed
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            message ?? 'Could not open the join form.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 15, height: 1.5, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          PartnerButton(label: 'Try again', onPressed: onRetry),
                          TextButton(
                            onPressed: () => signOut(context),
                            child: Text(
                              'Log out',
                              style: GoogleFonts.inter(fontWeight: FontWeight.w600, color: AppColors.error),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.primaryTint, borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
      child: Text(text, style: GoogleFonts.inter(fontSize: 14, height: 1.45, color: AppColors.secondary)),
    );
  }
}

class YearsStepper extends StatelessWidget {
  const YearsStepper({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return PartnerCard(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Less',
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: value > 0 ? () => onChanged(value - 1) : null,
          ),
          Expanded(
            child: Text(
              value == 0 ? 'Less than 1 year' : (value == 1 ? '1 year' : '$value years'),
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
          ),
          IconButton(
            tooltip: 'More',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: value < 60 ? () => onChanged(value + 1) : null,
          ),
        ],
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
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(height: 2),
              Text(value, style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }
}
