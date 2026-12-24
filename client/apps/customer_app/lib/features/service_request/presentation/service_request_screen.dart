import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/catalogue_model.dart';
import '../../../data/repositories/enquiry_repository.dart';

class ServiceRequestScreen extends StatefulWidget {
  const ServiceRequestScreen({super.key, required this.service});
  final ServiceModel service;

  @override
  State<ServiceRequestScreen> createState() => _ServiceRequestScreenState();
}

class _ServiceRequestScreenState extends State<ServiceRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();

  String _propertyType = 'Residential';
  String _timeSlot = 'morning';
  DateTime? _scheduledDate;
  bool _loading = false;

  static const _propertyTypes = ['Residential', 'Commercial', 'Industrial'];
  static const _timeSlots = [
    ('morning', 'Morning (9am – 12pm)'),
    ('afternoon', 'Afternoon (12pm – 4pm)'),
    ('evening', 'Evening (4pm – 7pm)'),
  ];

  @override
  void dispose() {
    _descCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked != null) setState(() => _scheduledDate = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_scheduledDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a preferred date')),
      );
      return;
    }
    setState(() => _loading = true);
    final repo = context.read<EnquiryRepository>();
    final result = await repo.createEnquiry(
      serviceId: widget.service.id,
      description: _descCtrl.text.trim(),
      propertyType: _propertyType,
      scheduledAt: _scheduledDate!.toUtc().toIso8601String(),
      timeSlot: _timeSlot,
      addressText: _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
      city: _cityCtrl.text.trim().isEmpty ? null : _cityCtrl.text.trim(),
    );
    setState(() => _loading = false);
    if (!mounted) return;
    result.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
      ),
      (_) => _showSuccess(),
    );
  }

  void _showSuccess() {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Request submitted!'),
        content: const Text(
            'Our team will review your requirement and send you a detailed quote shortly.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context); // back to service detail
            },
            child: const Text('OK'),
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
        title: const Text('Tell us what you need',
            style: TextStyle(color: Colors.white)),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Service chip
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.build_circle_outlined,
                              color: AppColors.secondary),
                          const SizedBox(width: AppSpacing.sm),
                          Text(widget.service.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary)),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Property type
                    const _Label('Property type'),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: _propertyTypes.map((t) {
                        final selected = t == _propertyType;
                        return ChoiceChip(
                          label: Text(t),
                          selected: selected,
                          onSelected: (_) => setState(() => _propertyType = t),
                          selectedColor: AppColors.secondary,
                          labelStyle: TextStyle(
                              color: selected ? Colors.white : AppColors.textPrimary,
                              fontWeight: FontWeight.w500),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Description
                    const _Label('Describe your requirement'),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 4,
                      decoration: _inputDec(
                          'e.g. Need 4 CCTV cameras installed in a 2-floor house'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Please describe your requirement' : null,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Address
                    const _Label('Service location (optional)'),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _addressCtrl,
                      decoration: _inputDec('e.g. 12 Main Street, Anna Nagar'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _cityCtrl,
                      decoration: _inputDec('City'),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Preferred date
                    const _Label('Preferred date'),
                    const SizedBox(height: AppSpacing.sm),
                    GestureDetector(
                      onTap: _pickDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md, vertical: 15),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today_outlined,
                                color: AppColors.textSecondary, size: 18),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              _scheduledDate != null
                                  ? '${_scheduledDate!.day}/${_scheduledDate!.month}/${_scheduledDate!.year}'
                                  : 'Select a date',
                              style: TextStyle(
                                  color: _scheduledDate != null
                                      ? AppColors.textPrimary
                                      : AppColors.textHint),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Time slot
                    const _Label('Preferred time'),
                    const SizedBox(height: AppSpacing.sm),
                    ..._timeSlots.map((slot) {
                      final (value, label) = slot;
                      return RadioListTile<String>(
                        value: value,
                        groupValue: _timeSlot,
                        onChanged: (v) => setState(() => _timeSlot = v!),
                        title: Text(label,
                            style: const TextStyle(
                                fontSize: 14, color: AppColors.textPrimary)),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: AppColors.secondary,
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: AppButton(
              label: 'Submit request',
              isLoading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      ),
    );
  }

  static InputDecoration _inputDec(String hint) => InputDecoration(
        hintText: hint,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          borderSide: const BorderSide(color: AppColors.secondary, width: 2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 14),
      );
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text,
        style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13,
            color: AppColors.textPrimary));
  }
}
