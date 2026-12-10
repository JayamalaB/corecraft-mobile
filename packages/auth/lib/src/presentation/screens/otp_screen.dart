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

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        }
      },
      builder: (context, state) {
        final isOtpSent = state is AuthOtpSent;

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
                    hint: '+91 98765 43210',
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
                            phoneNumber: state.phoneNumber,
                            otp: _otpController.text.trim(),
                          ),
                        ),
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
