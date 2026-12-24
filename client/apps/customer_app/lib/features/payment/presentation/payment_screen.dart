import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/booking_model.dart';
import '../../../data/repositories/booking_repository.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.bookingId});
  final String bookingId;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  BookingModel? _booking;
  bool _loading = true;
  String? _error;
  String _method = 'online';
  bool _paying = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await context.read<BookingRepository>().getBooking(widget.bookingId);
    result.fold(
      (f) => setState(() { _error = f.message; _loading = false; }),
      (b) => setState(() { _booking = b; _loading = false; }),
    );
  }

  Future<void> _pay() async {
    setState(() => _paying = true);
    // For now, mark as acknowledged and navigate to bookings
    // In production this would integrate with Razorpay
    await Future<void>.delayed(const Duration(seconds: 1));
    setState(() => _paying = false);
    if (!mounted) return;
    _showSuccess();
  }

  void _showSuccess() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Booking confirmed!'),
        content: Text(_method == 'online'
            ? 'Payment successful. Your booking is confirmed.'
            : 'Booking confirmed. Please pay the technician on-site.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.popUntil(context, (r) => r.isFirst);
            },
            child: const Text('Go to home'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        leading: BackButton(color: Colors.white),
        title: const Text('Payment', style: TextStyle(color: Colors.white)),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    final b = _booking!;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              // Booking summary card
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Booking summary',
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppColors.primary)),
                    const Divider(height: AppSpacing.lg),
                    _summaryRow('Service', b.service?.name ?? '—'),
                    const SizedBox(height: AppSpacing.sm),
                    _summaryRow('Booking code', b.code),
                    ...[
                      const SizedBox(height: AppSpacing.sm),
                      _summaryRow('Scheduled', _fmtDateTime(b.scheduledAt)),
                    ],
                    if (b.addressText != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      _summaryRow('Address', b.addressText!),
                    ],
                    const Divider(height: AppSpacing.lg),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total amount',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: AppColors.primary)),
                        Text(
                          '₹${b.total.toStringAsFixed(0)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                              color: AppColors.secondary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Payment method
              const Text('Payment method',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.textPrimary)),
              const SizedBox(height: AppSpacing.sm),
              _MethodTile(
                value: 'online',
                group: _method,
                icon: Icons.credit_card_outlined,
                label: 'Pay online',
                subtitle: 'UPI, Cards, Net Banking',
                onChanged: (v) => setState(() => _method = v),
              ),
              const SizedBox(height: AppSpacing.sm),
              _MethodTile(
                value: 'cash',
                group: _method,
                icon: Icons.payments_outlined,
                label: 'Pay on site',
                subtitle: 'Cash / card to technician after service',
                onChanged: (v) => setState(() => _method = v),
              ),

              if (_method == 'online') ...[
                const SizedBox(height: AppSpacing.lg),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.lock_outlined, size: 16, color: AppColors.secondary),
                      SizedBox(width: AppSpacing.sm),
                      Text('Secure payment powered by Razorpay',
                          style: TextStyle(fontSize: 12, color: AppColors.secondary)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppButton(
            label: _method == 'online' ? 'Pay now' : 'Confirm booking',
            isLoading: _paying,
            onPressed: _pay,
          ),
        ),
      ],
    );
  }

  static Widget _summaryRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(label,
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 13)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontWeight: FontWeight.w500, color: AppColors.textPrimary)),
        ),
      ],
    );
  }

  static String _fmtDateTime(DateTime dt) {
    final months = ['Jan','Feb','Mar','Apr','May','Jun',
                    'Jul','Aug','Sep','Oct','Nov','Dec'];
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    final ap = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day} ${months[dt.month - 1]}, $h:$m $ap';
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.value,
    required this.group,
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onChanged,
  });
  final String value;
  final String group;
  final IconData icon;
  final String label;
  final String subtitle;
  final void Function(String) onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = value == group;
    return GestureDetector(
      onTap: () => onChanged(value),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(
              color: selected ? AppColors.secondary : AppColors.border,
              width: selected ? 2 : 1),
        ),
        child: Row(
          children: [
            Icon(icon,
                color: selected ? AppColors.secondary : AppColors.textSecondary),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: selected ? AppColors.secondary : AppColors.primary)),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: selected ? AppColors.secondary : AppColors.textHint,
            ),
          ],
        ),
      ),
    );
  }
}
