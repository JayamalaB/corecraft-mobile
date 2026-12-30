import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/booking_model.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/customer_repository.dart';

class RaiseComplaintScreen extends StatefulWidget {
  const RaiseComplaintScreen({super.key});

  @override
  State<RaiseComplaintScreen> createState() => _RaiseComplaintScreenState();
}

class _RaiseComplaintScreenState extends State<RaiseComplaintScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _category = 'other';
  bool _loading = false;

  List<BookingModel> _bookings = [];
  BookingModel? _selectedBooking;
  bool _bookingsLoading = true;

  static const _categories = {
    'other': 'Other',
    'service_quality': 'Service quality',
    'payment': 'Payment issue',
    'behaviour': 'Technician behaviour',
    'delay': 'Delay / No show',
  };

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    final result = await context.read<BookingRepository>().getBookings();
    if (!mounted) return;
    result.fold(
      (_) => setState(() => _bookingsLoading = false),
      (list) => setState(() {
        _bookings = list;
        _bookingsLoading = false;
      }),
    );
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    final result = await context.read<CustomerRepository>().submitComplaint(
          subject: _subjectCtrl.text.trim(),
          description: _descCtrl.text.trim().isNotEmpty ? _descCtrl.text.trim() : null,
          category: _category,
          bookingId: _selectedBooking?.id,
        );

    if (!mounted) return;
    setState(() => _loading = false);

    result.fold(
      (failure) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message), backgroundColor: AppColors.error),
      ),
      (_) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.check_circle_outline, color: AppColors.success, size: 48),
            title: const Text('Complaint submitted'),
            content: const Text(
              'Your complaint has been raised. Our support team will review it and get back to you.',
              textAlign: TextAlign.center,
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.pop();
                },
                child: const Text('OK'),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Raise a complaint'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpacing.sm),
              _Label('Category'),
              const SizedBox(height: AppSpacing.xs),
              DropdownButtonFormField<String>(
                value: _category,
                decoration: _inputDecoration(Icons.category_outlined, 'Select category'),
                items: _categories.entries
                    .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                    .toList(),
                onChanged: (v) => setState(() => _category = v ?? 'other'),
              ),
              const SizedBox(height: AppSpacing.md),
              _Label('Subject *'),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                controller: _subjectCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: _inputDecoration(Icons.subject_outlined, 'Brief description of the issue'),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Please enter a subject';
                  if (v.trim().length < 5) return 'Subject must be at least 5 characters';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _Label('Linked booking (optional)'),
              const SizedBox(height: AppSpacing.xs),
              if (_bookingsLoading)
                Container(
                  height: 52,
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  ),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                DropdownButtonFormField<BookingModel?>(
                  value: _selectedBooking,
                  decoration: _inputDecoration(Icons.receipt_long_outlined, 'Select a booking'),
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem<BookingModel?>(
                      value: null,
                      child: Text('None'),
                    ),
                    ..._bookings.map(
                      (b) => DropdownMenuItem<BookingModel?>(
                        value: b,
                        child: Text(
                          '${b.code} – ${b.service?.name ?? b.status}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _selectedBooking = v),
                ),
              const SizedBox(height: AppSpacing.md),
              _Label('Description (optional)'),
              const SizedBox(height: AppSpacing.xs),
              TextFormField(
                controller: _descCtrl,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Provide more details about your complaint...',
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                    borderSide: const BorderSide(color: AppColors.secondary, width: 2),
                  ),
                  contentPadding: const EdgeInsets.all(AppSpacing.md),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                label: 'Submit complaint',
                isLoading: _loading,
                onPressed: _submit,
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Our support team will review your complaint and respond within 24–48 hours.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(IconData icon, String hint) => InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: AppColors.textHint),
        filled: true,
        fillColor: AppColors.background,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.secondary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 15),
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context)
          .textTheme
          .labelMedium
          ?.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
    );
  }
}
