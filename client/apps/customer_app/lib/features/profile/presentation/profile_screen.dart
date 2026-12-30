import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../data/repositories/customer_repository.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthUnauthenticated) {
            context.go('/onboarding');
          }
        },
        // Don't rebuild during mid-session re-checks — keep showing last known data
        buildWhen: (_, curr) => curr is! AuthLoading,
        builder: (context, state) {
          if (state is AuthInitial || state is AuthLoading) {
            return CustomScrollView(
              slivers: [const _LoadingHeader(), SliverFillRemaining()],
            );
          }
          final name = state is AuthAuthenticated ? state.user.name : null;
          final phone = state is AuthAuthenticated ? state.user.phoneNumber : null;
          final email = state is AuthAuthenticated ? state.user.email : null;
          return CustomScrollView(
            slivers: [
              _ProfileHeader(name: name, phone: phone, email: email),
              SliverList.list(
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  _SectionLabel(label: 'Account'),
                  _MenuItem(
                    icon: Icons.location_on_outlined,
                    label: 'My addresses',
                    onTap: () => context.push('/profile/addresses'),
                  ),
                  _MenuItem(
                    icon: Icons.history_outlined,
                    label: 'Booking history',
                    onTap: () => context.go('/bookings'),
                  ),
                  _MenuItem(
                    icon: Icons.notifications_outlined,
                    label: 'Notifications',
                    onTap: () {},
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _SectionLabel(label: 'Support'),
                  _MenuItem(
                    icon: Icons.chat_bubble_outline,
                    label: 'Raise a complaint',
                    onTap: () => context.push('/profile/complaints'),
                  ),
                  _MenuItem(
                    icon: Icons.help_outline,
                    label: 'Help & FAQs',
                    onTap: () {},
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _SectionLabel(label: 'About'),
                  _MenuItem(
                    icon: Icons.info_outline,
                    label: 'About CoreCraft',
                    onTap: () {},
                  ),
                  _MenuItem(
                    icon: Icons.gavel_outlined,
                    label: 'Terms & conditions',
                    onTap: () {},
                  ),
                  _MenuItem(
                    icon: Icons.privacy_tip_outlined,
                    label: 'Privacy policy',
                    onTap: () {},
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.logout, color: AppColors.error),
                      label: const Text('Log out',
                          style: TextStyle(color: AppColors.error)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.error),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        ),
                      ),
                      onPressed: () => _confirmLogout(context),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmLogout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will be signed out of your account.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.read<AuthBloc>().add(const AuthLogout());
            },
            child: const Text('Log out', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}

class _LoadingHeader extends StatelessWidget {
  const _LoadingHeader();

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Container(
        color: AppColors.primary,
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.md, AppSpacing.xxl, AppSpacing.md, AppSpacing.lg),
        child: Row(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: AppColors.accent.withOpacity(0.5),
              child: const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 120, height: 14, decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(4),
                )),
                const SizedBox(height: 8),
                Container(width: 80, height: 11, decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(4),
                )),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({this.name, this.phone, this.email});
  final String? name;
  final String? phone;
  final String? email;

  bool get _hasName {
    if (name == null || name!.trim().isEmpty) return false;
    // Treat phone-number placeholders as no name
    final stripped = name!.replaceAll(RegExp(r'[\s+\-()]'), '');
    return !RegExp(r'^\d{7,}$').hasMatch(stripped);
  }

  String get _displayName => _hasName ? name! : (phone ?? 'Your profile');

  String get _avatarLabel {
    if (_hasName) return name![0].toUpperCase();
    if (phone != null && phone!.length >= 2) {
      return phone![phone!.length - 2].toUpperCase();
    }
    return '?';
  }

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Container(
        color: AppColors.primary,
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.md, AppSpacing.xxl, AppSpacing.md, AppSpacing.lg),
        child: Row(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: AppColors.accent,
              child: Text(
                _avatarLabel,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _displayName,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700),
                  ),
                  if (!_hasName) ...[
                    const SizedBox(height: 3),
                    const Text('Tap ✏ to add your name',
                        style: TextStyle(color: Colors.white54, fontSize: 12)),
                  ],
                  if (_hasName && phone != null) ...[
                    const SizedBox(height: 2),
                    Text(phone!,
                        style:
                            const TextStyle(color: Colors.white70, fontSize: 13)),
                  ],
                  if (email != null) ...[
                    const SizedBox(height: 2),
                    Text(email!,
                        style:
                            const TextStyle(color: Colors.white60, fontSize: 12)),
                  ],
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: Colors.white70),
              onPressed: () => _showEditSheet(context),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => RepositoryProvider.value(
        value: context.read<CustomerRepository>(),
        child: BlocProvider.value(
          value: context.read<AuthBloc>(),
          child: _EditProfileSheet(currentName: name, currentPhone: phone, currentEmail: email),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xs),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 7),
          Text(
            label.toUpperCase(),
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
                color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({this.currentName, this.currentPhone, this.currentEmail});
  final String? currentName;
  final String? currentPhone;
  final String? currentEmail;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final raw = widget.currentName ?? '';
    final isPhone = raw.startsWith('+') || RegExp(r'^\d{8,}$').hasMatch(raw);
    _nameCtrl = TextEditingController(text: isPhone ? '' : raw);
    _emailCtrl = TextEditingController(text: widget.currentEmail ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final email = _emailCtrl.text.trim();
    final result = await context.read<CustomerRepository>().updateProfile(
          name: _nameCtrl.text.trim(),
          email: email.isNotEmpty ? email : null,
        );
    if (!mounted) return;
    setState(() => _loading = false);
    result.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
      ),
      (_) {
        context.read<AuthBloc>().add(const AuthCheckStatus());
        final messenger = ScaffoldMessenger.of(context);
        Navigator.pop(context);
        messenger.showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text('Profile updated successfully'),
              ],
            ),
            backgroundColor: AppColors.success,
            duration: Duration(seconds: 2),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.md, right: AppSpacing.md,
        top: AppSpacing.md,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.md,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Edit profile',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary)),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
            if (widget.currentPhone != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.phone_outlined, color: AppColors.textHint, size: 18),
                    const SizedBox(width: AppSpacing.sm),
                    Text(widget.currentPhone!,
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 14)),
                    const Spacer(),
                    const Icon(Icons.lock_outline, color: AppColors.textHint, size: 14),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text('Full name *',
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Your full name',
                prefixIcon: const Icon(Icons.person_outline, color: AppColors.textHint),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  borderSide: const BorderSide(color: AppColors.secondary, width: 2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 15),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Please enter your name';
                if (v.trim().length < 2) return 'Name must be at least 2 characters';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Email (optional)',
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                hintText: 'your@email.com',
                prefixIcon: const Icon(Icons.email_outlined, color: AppColors.textHint),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  borderSide: const BorderSide(color: AppColors.secondary, width: 2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 15),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');
                if (!emailRegex.hasMatch(v.trim())) return 'Enter a valid email';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(label: 'Save', isLoading: _loading, onPressed: _save),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        color: AppColors.surface,
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
        child: Row(
          children: [
            Icon(icon, color: AppColors.secondary, size: 20),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                    fontSize: 14, color: AppColors.textPrimary),
              ),
            ),
            const Icon(Icons.chevron_right,
                color: AppColors.textHint, size: 20),
          ],
        ),
      ),
    );
  }
}
