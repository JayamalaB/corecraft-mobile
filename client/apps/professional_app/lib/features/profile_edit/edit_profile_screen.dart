import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/di.dart';
import '../../shared/friendly_error.dart';
import '../../shared/refresh.dart';
import '../../shared/widgets/partner_ui.dart';
import '../../shared/widgets/saved_data_banner.dart';
import '../help/help_sheet.dart';
import '../join/join_screen.dart' show YearsStepper;
import '../join/join_store.dart' show JoinOptions;
import '../my_profile/my_profile_store.dart';
import '../registration/presentation/widgets/onboarding_scaffold.dart' show FieldLabel, ToggleChip;
import 'profile_request.dart';

/// The fields a partner changed, in the server's format, e.g. { "email": "...", "skills": [ids] }.
/// Only real changes are included (the server checks again).
Map<String, Object> profileChanges({
  required MyProfile me,
  required String name,
  required String email,
  required String? city,
  required int experienceYears,
  required String address,
  required String bio,
  required Set<String> skillIds,
}) {
  final changes = <String, Object>{};
  if (name.trim() != me.name) changes['name'] = name.trim();
  if (email.trim().toLowerCase() != (me.email ?? '').trim().toLowerCase()) changes['email'] = email.trim();
  if (city != null && city.toLowerCase() != (me.city ?? '').trim().toLowerCase()) changes['city'] = city;
  if (experienceYears != (me.experienceYears ?? 0)) changes['experienceYears'] = experienceYears;
  if (address.trim() != (me.address ?? '')) changes['address'] = address.trim();
  if (bio.trim() != (me.bio ?? '')) changes['bio'] = bio.trim();
  final before = me.skillIds.toSet();
  if (skillIds.length != before.length || !skillIds.containsAll(before)) changes['skills'] = skillIds.toList();
  return changes;
}

/// Edit my details and skills → sent to the CoreCraft team for approval (decided 31 Dec).
/// The profile changes only after the team approves. Phone and documents are not here
/// (phone = login; documents have their own screen).
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final MyProfileStore _profile = getIt<MyProfileStore>();
  final ProfileRequestStore _requests = getIt<ProfileRequestStore>();

  JoinOptions? _options;
  String? _optionsError;

  // The form, filled from the profile once.
  bool _filled = false;
  String _name = '';
  String _email = '';
  String? _city;
  int _experience = 0;
  String _address = '';
  String _bio = '';
  final Set<String> _skills = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requests.load(force: true);
      _loadOptions();
    });
  }

  Future<void> _loadOptions() async {
    setState(() => _optionsError = null);
    try {
      final res = await getIt<Dio>().get<Map<String, dynamic>>('/professional/join-options');
      final json = res.data?['data'] as Map<String, dynamic>?;
      if (!mounted) return;
      setState(() => _options = json == null ? null : JoinOptions.fromJson(json));
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _optionsError = friendlyError(e, 'Could not load the skills and cities. Please try again.'));
    }
  }

  void _fill(MyProfile me, JoinOptions options) {
    if (_filled) return;
    _filled = true;
    _name = me.name == 'Partner' ? '' : me.name;
    _email = me.email ?? '';
    final current = (me.city ?? '').trim().toLowerCase();
    _city = options.cities.where((c) => c.toLowerCase() == current).firstOrNull;
    _experience = me.experienceYears ?? 0;
    _address = me.address ?? '';
    _bio = me.bio ?? '';
    _skills
      ..clear()
      ..addAll(me.skillIds);
  }

  Future<void> _send(MyProfile me) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

    if (_name.trim().length < 2) return say('Enter your full name.');
    if (_email.trim().isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.trim())) {
      return say('Enter a valid email, or leave it empty.');
    }
    if (_skills.isEmpty) return say('Pick at least one skill.');
    final changes = profileChanges(
      me: me,
      name: _name,
      email: _email,
      city: _city,
      experienceYears: _experience,
      address: _address,
      bio: _bio,
      skillIds: _skills,
    );
    if (changes.isEmpty) return say("You haven't changed anything yet.");

    final error = await _requests.send(changes);
    if (!mounted) return;
    say(error ?? 'Sent. The CoreCraft team will check your changes.');
  }

  Future<void> _cancel() async {
    final messenger = ScaffoldMessenger.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel your request?'),
        content: const Text('Your profile stays as it is now. You can send new changes any time.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel request')),
        ],
      ),
    );
    if (sure != true) return;
    final error = await _requests.cancel();
    messenger.showSnackBar(SnackBar(content: Text(error ?? 'Request cancelled.')));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_profile, _requests]),
      builder: (context, _) {
        final me = _profile.profile;
        final options = _options;
        final request = _requests.request;
        final Widget body;
        if (me == null) {
          body = const EmptyView(title: 'Profile not loaded', message: 'Go back and pull down to refresh.');
        } else if (_requests.state == ProfileRequestState.idle ||
            (_requests.state == ProfileRequestState.loading && request == null && !_requests.enabled)) {
          body = const Center(child: CircularProgressIndicator());
        } else if (_requests.state == ProfileRequestState.error && !_requests.enabled) {
          // Couldn't ask the server (no network / server down): say so, don't pretend editing is closed.
          body = EmptyView(
            icon: Icons.cloud_off_outlined,
            title: "Couldn't load your profile requests",
            message: 'Check your internet connection and try again.',
            actionLabel: 'Try again',
            action: () => _requests.load(force: true),
          );
        } else if (!_requests.enabled) {
          body = _ClosedView(onHelp: () => showHelpSheet(context));
        } else if (request != null && request.isWaiting) {
          body = _WaitingView(request: request, busy: _requests.busy, onCancel: _cancel);
        } else if (options == null) {
          body = _optionsError == null
              ? const Center(child: CircularProgressIndicator())
              : EmptyView(
                  icon: Icons.cloud_off_outlined,
                  title: "Couldn't load the form",
                  message: _optionsError!,
                  actionLabel: 'Try again',
                  action: _loadOptions,
                );
        } else {
          _fill(me, options);
          body = _form(me, options, request);
        }
        return Scaffold(
          body: Column(
            children: [
              StepHeader(title: 'Edit my profile', onBack: () => context.canPop() ? context.pop() : context.go('/profile-ratings')),
              Expanded(child: body),
            ],
          ),
        );
      },
    );
  }

  Widget _form(MyProfile me, JoinOptions options, ProfileRequest? last) {
    final sending = _requests.busy;
    return RefreshIndicator(
      onRefresh: () => refreshOrTell(context, () => _requests.load(force: true), gotFresh: () => _requests.isFresh),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          if (last != null && last.status == ProfileRequestStatus.rejected) ...[
            _Notice(
              color: AppColors.error,
              icon: Icons.error_outline,
              text: 'Your last request was not approved'
                  '${last.rejectReason != null ? ': ${withFullStop(last.rejectReason!)}' : '.'} You can send it again.',
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          const _Notice(
            color: AppColors.secondary,
            icon: Icons.verified_user_outlined,
            text: 'The CoreCraft team checks changes before they show on your profile. '
                'To change your mobile number, contact support.',
          ),
          const SizedBox(height: AppSpacing.lg),
          const FieldLabel('Full name'),
          TextFormField(
            initialValue: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(hintText: 'e.g. Ravi Kumar'),
            onChanged: (v) => _name = v,
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          const FieldLabel('Email', optional: true),
          TextFormField(
            initialValue: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(hintText: 'name@example.com'),
            onChanged: (v) => _email = v,
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          const FieldLabel('City'),
          DropdownButtonFormField<String>(
            initialValue: _city,
            hint: Text(me.city ?? 'Pick your city'),
            icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textSecondary),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            items: [for (final c in options.cities) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) => setState(() => _city = v),
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          const FieldLabel('Years of experience'),
          YearsStepper(value: _experience, onChanged: (v) => setState(() => _experience = v)),
          const SizedBox(height: AppSpacing.lg - 4),
          const FieldLabel('Your skills'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final s in options.skills)
                ToggleChip(
                  label: s.name,
                  selected: _skills.contains(s.id),
                  onTap: () => setState(() {
                    if (!_skills.remove(s.id)) _skills.add(s.id);
                  }),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          const FieldLabel('Address', optional: true),
          TextFormField(
            initialValue: _address,
            maxLines: 2,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Door no., street, area'),
            onChanged: (v) => _address = v,
          ),
          const SizedBox(height: AppSpacing.sm),
          const FieldLabel('About your work', optional: true),
          TextFormField(
            initialValue: _bio,
            maxLines: 3,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'e.g. 6 years of CCTV fitting for homes and shops'),
            onChanged: (v) => _bio = v,
          ),
          const SizedBox(height: AppSpacing.md),
          PartnerButton(
            label: sending ? 'Sending…' : 'Send for approval',
            orange: true,
            onPressed: sending ? null : () => _send(me),
          ),
        ],
      ),
    );
  }
}

/// Editing is not open on this server yet (the admin team's approve screen is not ready).
class _ClosedView extends StatelessWidget {
  const _ClosedView({required this.onHelp});

  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return EmptyView(
      icon: Icons.edit_off_outlined,
      title: 'Editing opens soon',
      message: 'For now, to change your details or skills, please contact the CoreCraft team.',
      actionLabel: 'Contact support',
      action: onHelp,
    );
  }
}

/// A request is waiting: what was sent, and Cancel.
class _WaitingView extends StatelessWidget {
  const _WaitingView({required this.request, required this.busy, required this.onCancel});

  final ProfileRequest request;
  final bool busy;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final sent = request.createdAt;
    final store = getIt<ProfileRequestStore>();
    return RefreshIndicator(
      onRefresh: () => refreshOrTell(context, () => store.load(force: true), gotFresh: () => store.isFresh),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
          _Notice(
            color: const Color(0xFFB45309),
            icon: Icons.hourglass_top_rounded,
            text: 'Waiting for the CoreCraft team'
                '${sent != null ? ' · sent ${SavedDataBanner.when(sent)}' : ''}. '
                'Your profile changes when they approve.',
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionTitle('Your changes'),
          const SizedBox(height: AppSpacing.sm),
          PartnerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, c) in request.changes.indexed) ...[
                  if (i > 0) const Divider(height: 24),
                  Text(c.label, style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 4),
                  Text(
                    c.from ?? '—',
                    style: GoogleFonts.inter(fontSize: 14.5, color: AppColors.textSecondary, decoration: TextDecoration.lineThrough),
                  ),
                  Text(
                    c.to ?? '(empty)',
                    style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          OutlinedButton(onPressed: busy ? null : onCancel, child: Text(busy ? 'Cancelling…' : 'Cancel request')),
        ],
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.color, required this.icon, required this.text});

  final Color color;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd + 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: AppSpacing.sm + 4),
          Expanded(child: Text(text, style: GoogleFonts.inter(fontSize: 14, height: 1.45, color: color))),
        ],
      ),
    );
  }
}

/// On Profile: the latest request's state (waiting / approved / not approved). Tap → Edit.
class ProfileRequestBanner extends StatelessWidget {
  const ProfileRequestBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final store = getIt<ProfileRequestStore>();
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final request = store.request;
        if (!store.enabled || request == null) return const SizedBox.shrink();
        final (Color, IconData, String)? look = request.isWaiting
            ? (const Color(0xFFB45309), Icons.hourglass_top_rounded, 'Your profile changes are waiting for the CoreCraft team.')
            : !request.shouldShowResult(DateTime.now())
                ? null
                : request.status == ProfileRequestStatus.approved
                    ? (AppColors.success, Icons.check_circle_outline, 'Your profile changes were approved.')
                    : (
                        AppColors.error,
                        Icons.error_outline,
                        'Your profile changes were not approved${request.rejectReason != null ? ': ${request.rejectReason}' : '.'}',
                      );
        if (look == null) return const SizedBox.shrink();
        final (color, icon, text) = look;
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd + 2),
            onTap: () => context.push('/profile/edit'),
            child: _Notice(color: color, icon: icon, text: text),
          ),
        );
      },
    );
  }
}

/// Adds a full stop when the admin's reason doesn't already end with one,
/// so "...as on Aadhaar" + "You can send it again." reads as two sentences.
String withFullStop(String text) =>
    RegExp(r'[.!?]$').hasMatch(text) ? text : '$text.';
