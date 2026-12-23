import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../data/registration_demo_data.dart';
import '../domain/registration_draft.dart';
import 'widgets/onboarding_scaffold.dart';

/// Registration step 1 of 4 (mock page 2): partner type, name, verified mobile, email, city.
class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final RegistrationDraft _draft = getIt<RegistrationDraft>();
  late final _nameController = TextEditingController(text: _draft.fullName);
  late final _emailController = TextEditingController(text: _draft.email);
  late final _phoneController = TextEditingController(text: _verifiedPhone(context));

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  /// The number the partner logged in with, e.g. "+91 90031 22456".
  String _verifiedPhone(BuildContext context) {
    final state = context.read<AuthBloc>().state;
    final phone = state is AuthAuthenticated ? state.user.phoneNumber : '';
    if (phone.length != 13) return phone;
    return '+91 ${phone.substring(3, 8)} ${phone.substring(8)}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _draft,
      builder: (context, _) => OnboardingScaffold(
        step: 1,
        title: 'Join CoreCraft',
        subtitle: 'Step 1 of 4 · Your profile',
        editTitle: 'Your profile',
        buttonLabel: 'Next: KYC documents',
        onContinue: _draft.fullName.trim().length < 2 ? null : () => context.push('/kyc'),
        children: [
          const FieldLabel('I am joining as'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 2.3,
            children: [
              for (final type in demoPartnerTypes)
                _PartnerTypeCard(
                  option: type,
                  selected: _draft.partnerTypeId == type.id,
                  onTap: () => _draft.update(() => _draft.partnerTypeId = type.id),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          const FieldLabel('Full name'),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(hintText: 'e.g. Ravi Kumar'),
            onChanged: (value) => _draft.update(() => _draft.fullName = value),
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          const FieldLabel('Mobile number'),
          TextField(
            enabled: false,
            controller: _phoneController,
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
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'name@example.com'),
            onChanged: (value) => _draft.update(() => _draft.email = value),
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          const FieldLabel('City'),
          DropdownButtonFormField<String>(
            initialValue: _draft.city,
            icon: const Icon(Icons.keyboard_arrow_down, color: AppColors.textSecondary),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            items: [for (final city in demoCities) DropdownMenuItem(value: city, child: Text(city))],
            onChanged: (value) => _draft.update(() => _draft.city = value ?? _draft.city),
          ),
        ],
      ),
    );
  }
}

class _PartnerTypeCard extends StatelessWidget {
  const _PartnerTypeCard({required this.option, required this.selected, required this.onTap});

  final PartnerTypeOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.radiusMd + 2);
    return Material(
      color: selected ? AppColors.primaryTint : AppColors.surface,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: selected ? AppColors.secondary : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                option.title,
                style: GoogleFonts.inter(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.secondary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                option.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
