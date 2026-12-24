import 'dart:async';

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../shared/offline_cache.dart';
import '../../../shared/widgets/partner_ui.dart';

/// Partner login (mock page 1) with the OTP step in the same style.
/// Uses the shared AuthBloc: AuthRequestOtp → AuthOtpSent → AuthVerifyOtp → AuthAuthenticated.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _resendSeconds = 30;

  final _phoneController = TextEditingController();
  final _phoneFocus = FocusNode();
  final _otpController = TextEditingController();

  bool _isOtpStep = false;

  /// Set by "Join as a technician or business": after the OTP, open Registration.
  bool _isJoining = false;
  String _phoneNumber = '';
  String? _devOtp;
  int _resendIn = 0;
  Timer? _resendTimer;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneController.dispose();
    _phoneFocus.dispose();
    _otpController.dispose();
    super.dispose();
  }

  bool get _isPhoneValid => _phoneController.text.length == 10;

  void _sendOtp() {
    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(AuthRequestOtp(phoneNumber: _phoneController.text));
  }

  void _resendOtp() {
    _otpController.clear();
    context.read<AuthBloc>().add(AuthRequestOtp(phoneNumber: _phoneNumber));
  }

  void _verifyOtp() {
    context.read<AuthBloc>().add(
          AuthVerifyOtp(phoneNumber: _phoneNumber, otp: _otpController.text),
        );
  }

  void _changeNumber() {
    _resendTimer?.cancel();
    setState(() {
      _isOtpStep = false;
      _devOtp = null;
      _otpController.clear();
    });
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendIn = _resendSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _resendIn <= 1) {
        timer.cancel();
        if (mounted) setState(() => _resendIn = 0);
        return;
      }
      setState(() => _resendIn--);
    });
  }

  /// "+919876543210" → "+91 98765 43210"
  String get _prettyPhone {
    final normalized = AuthRepositoryImpl.normalizeIndianPhone(_phoneNumber);
    if (normalized.length != 13) return normalized;
    return '+91 ${normalized.substring(3, 8)} ${normalized.substring(8)}';
  }

  void _onAuthState(BuildContext context, AuthState state) {
    if (state is AuthOtpSent) {
      setState(() {
        _isOtpStep = true;
        _phoneNumber = state.phoneNumber;
        _devOtp = state.devOtp;
        _otpController.text = state.devOtp ?? '';
      });
      _startResendCountdown();
    } else if (state is AuthAuthenticated) {
      // A new login: forget any saved data from an earlier partner on this phone, before
      // the next screen loads (and saves) this partner's data.
      final router = GoRouter.of(context);
      final next = _isJoining ? '/join' : '/dashboard';
      // Joining → the join form; normal login → home (which offers Join to new numbers too).
      // TODO(phase-1): decide with GET /professional/me (isRegistered) instead of the link.
      unawaited(OfflineCache.clear().then((_) => router.go(next)));
    } else if (state is AuthError) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(state.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: _onAuthState,
      builder: (context, state) {
        final isLoading = state is AuthLoading;
        return Scaffold(
          backgroundColor: AppColors.surface,
          // Fills the screen, and scrolls when the keyboard takes space.
          body: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _BrandHeader(),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg - 2,
                          AppSpacing.xl,
                          AppSpacing.lg - 2,
                          AppSpacing.lg,
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: _isOtpStep ? _buildOtpStep(isLoading) : _buildPhoneStep(isLoading),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPhoneStep(bool isLoading) {
    return Column(
      key: const ValueKey('phone'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Heading(_isJoining ? 'Join CoreCraft' : 'Welcome, partner'),
        const SizedBox(height: AppSpacing.sm + 4),
        _Subtitle(
          _isJoining
              ? 'Verify your mobile number to start. Registration takes about 5 minutes.'
              : 'Log in to see your jobs, update work status and track your earnings.',
        ),
        const SizedBox(height: AppSpacing.lg + 4),
        Text(
          _isJoining ? 'Your mobile number' : 'Registered mobile number',
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
        ),
        const SizedBox(height: AppSpacing.sm + 4),
        Row(
          children: [
            Container(
              height: 56,
              width: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: AppColors.border),
              ),
              child: Text('+91', style: GoogleFonts.inter(fontSize: 17, color: AppColors.textPrimary)),
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: TextField(
                controller: _phoneController,
                focusNode: _phoneFocus,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                style: GoogleFonts.inter(fontSize: 17, letterSpacing: 0.5),
                decoration: const InputDecoration(
                  hintText: '98765 43210',
                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 17),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _isPhoneValid ? _sendOtp() : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg + 4),
        PartnerButton(
          label: 'Send OTP',
          isLoading: isLoading,
          onPressed: _isPhoneValid ? _sendOtp : null,
        ),
        const Spacer(),
        const SizedBox(height: AppSpacing.xl),
        Center(
          child: Text(
            _isJoining ? 'Already a partner?' : 'New to CoreCraft?',
            style: GoogleFonts.inter(fontSize: 15, color: AppColors.textSecondary),
          ),
        ),
        Center(
          child: TextButton(
            onPressed: () {
              setState(() => _isJoining = !_isJoining);
              _phoneFocus.requestFocus();
            },
            child: Text(
              _isJoining ? 'Log in instead' : 'Join as a technician or business',
              style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.secondary),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOtpStep(bool isLoading) {
    return Column(
      key: const ValueKey('otp'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Heading('Enter the OTP'),
        const SizedBox(height: AppSpacing.sm + 4),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _Subtitle('Sent to $_prettyPhone  '),
            InkWell(
              onTap: isLoading ? null : _changeNumber,
              child: Text(
                'Change',
                style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.secondary),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_devOtp != null) ...[
          DevOtpBanner(otp: _devOtp!),
          const SizedBox(height: AppSpacing.md),
        ],
        _OtpBoxes(
          controller: _otpController,
          onChanged: () => setState(() {}),
          onCompleted: isLoading ? null : _verifyOtp,
        ),
        const SizedBox(height: AppSpacing.lg + 4),
        PartnerButton(
          label: 'Verify and continue',
          isLoading: isLoading,
          onPressed: _otpController.text.length == 6 ? _verifyOtp : null,
        ),
        const SizedBox(height: AppSpacing.md),
        Center(
          child: _resendIn > 0
              ? Text(
                  'Resend OTP in 0:${_resendIn.toString().padLeft(2, '0')}',
                  style: GoogleFonts.inter(fontSize: 15, color: AppColors.textSecondary),
                )
              : TextButton(
                  onPressed: isLoading ? null : _resendOtp,
                  child: Text(
                    'Resend OTP',
                    style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.secondary),
                  ),
                ),
        ),
        const Spacer(),
      ],
    );
  }
}

/// Blue top block with rounded bottom corners: logo, word mark, "Partner app", tagline.
class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(40)),
      ),
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + AppSpacing.xxl,
        bottom: AppSpacing.xl + 8,
      ),
      child: Column(
        children: [
          const CoreCraftLogo(size: 64),
          const SizedBox(height: AppSpacing.md + 4),
          const CoreCraftWordmark(),
          const SizedBox(height: AppSpacing.md),
          const PillTag(label: 'Partner app'),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Trust is our Core',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontStyle: FontStyle.italic,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.primary),
      );
}

class _Subtitle extends StatelessWidget {
  const _Subtitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: GoogleFonts.inter(fontSize: 14.5, height: 1.5, color: AppColors.textSecondary),
      );
}

/// Six OTP boxes driven by one hidden text field (so paste and autofill still work).
class _OtpBoxes extends StatefulWidget {
  const _OtpBoxes({required this.controller, required this.onChanged, this.onCompleted});

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback? onCompleted;

  @override
  State<_OtpBoxes> createState() => _OtpBoxesState();
}

class _OtpBoxesState extends State<_OtpBoxes> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    // Open the keyboard straight away unless the dev OTP is already filled in.
    if (widget.controller.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.controller.text;
    return GestureDetector(
      onTap: _focus.requestFocus,
      child: Stack(
        children: [
          // The real input: invisible, but focused and receiving the digits.
          Opacity(
            opacity: 0,
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (value) {
                widget.onChanged();
                if (value.length == 6) widget.onCompleted?.call();
              },
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < 6; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 0.9,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i < code.length ? AppColors.primaryTint : AppColors.surface,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(
                          // Highlight the box the next digit goes into.
                          color: _focus.hasFocus && i == code.length.clamp(0, 5)
                              ? AppColors.secondary
                              : AppColors.border,
                          width: _focus.hasFocus && i == code.length.clamp(0, 5) ? 2 : 1,
                        ),
                      ),
                      child: Text(
                        i < code.length ? code[i] : '',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
