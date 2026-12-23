import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  // The screen keeps its own step, so an error (e.g. a wrong OTP)
  // shows a message but does not send the user back to the phone step.
  bool _isOtpSent = false;
  String _phoneNumber = '';

  // Only set when the server runs in dev OTP mode (local testing, no real SMS).
  String? _devOtp;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _changeNumber() {
    setState(() {
      _isOtpSent = false;
      _otpController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthOtpSent) {
          setState(() {
            _isOtpSent = true;
            _phoneNumber = state.phoneNumber;
            _devOtp = state.devOtp;
            if (state.devOtp != null) _otpController.text = state.devOtp!;
          });
        }
        if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        }
      },
      builder: (context, state) {
        final isOtpSent = _isOtpSent;

        return Scaffold(
          appBar: AppBar(title: const Text('Sign in')),
          body: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.xl),
                Text(
                  isOtpSent ? 'Enter OTP' : 'Enter your phone number',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                if (!isOtpSent) ...[
                  AppTextField(
                    label: 'Phone Number',
                    hint: '98765 43210',
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    prefixIcon: Icons.phone_outlined,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Send OTP',
                    isLoading: state is AuthLoading,
                    onPressed: () => context.read<AuthBloc>().add(
                          AuthRequestOtp(
                            phoneNumber: _phoneController.text.trim(),
                          ),
                        ),
                  ),
                ] else ...[
                  if (_devOtp != null) ...[
                    DevOtpBanner(otp: _devOtp!),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppTextField(
                    label: 'OTP',
                    hint: '------',
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.lock_outline,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Verify OTP',
                    isLoading: state is AuthLoading,
                    onPressed: () => context.read<AuthBloc>().add(
                          AuthVerifyOtp(
                            phoneNumber: _phoneNumber,
                            otp: _otpController.text.trim(),
                          ),
                        ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: state is AuthLoading ? null : _changeNumber,
                    child: Text('Change number ($_phoneNumber)'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shown only in dev OTP mode: the server returned the code instead of sending an SMS.
/// Public so each app's own login screen can show it too.
class DevOtpBanner extends StatelessWidget {
  const DevOtpBanner({super.key, required this.otp});

  final String otp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warningTint,
        border: Border.all(color: AppColors.warning),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        children: [
          const Icon(Icons.bug_report_outlined, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: 'Test OTP (dev mode, no SMS sent): ',
                children: [
                  TextSpan(
                    text: otp,
                    style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
