import 'dart:typed_data';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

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
  final List<XFile> _pickedFiles = [];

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
      firstDate: DateTime.now().add(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked != null) setState(() => _scheduledDate = picked);
  }

  Future<void> _pickPhoto() async {
    if (_pickedFiles.length >= 5) return;
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file != null) setState(() => _pickedFiles.add(file));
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
      addressText: _addressCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
    );
    if (!mounted) return;
    if (result.isLeft()) {
      setState(() => _loading = false);
      result.fold(
        (f) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
        ),
        (_) {},
      );
      return;
    }
    final enquiry = result.getRight().toNullable()!;
    for (final file in _pickedFiles) {
      await repo.uploadMedia(enquiry.id, file);
    }
    setState(() => _loading = false);
    if (!mounted) return;
    _showSuccess();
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
                    const _Label('Describe your requirement *'),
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
                    const _Label('Service location *'),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _addressCtrl,
                      decoration: _inputDec('e.g. 12 Main Street, Anna Nagar'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Please enter the service address' : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _cityCtrl,
                      decoration: _inputDec('City *'),
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Please enter the city' : null,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Preferred date
                    const _Label('Preferred date *'),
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
                    const SizedBox(height: AppSpacing.md),

                    // Photos
                    const _Label('Photos (optional)'),
                    const SizedBox(height: 4),
                    const Text(
                      'Upload photos to give us a better idea of the work (max 5)',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _StagedPhotoRow(
                      files: _pickedFiles,
                      onAdd: _pickedFiles.length < 5 ? _pickPhoto : null,
                      onRemove: (int i) => setState(() => _pickedFiles.removeAt(i)),
                    ),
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

class _StagedPhotoRow extends StatelessWidget {
  const _StagedPhotoRow({
    required this.files,
    required this.onAdd,
    required this.onRemove,
  });

  final List<XFile> files;
  final VoidCallback? onAdd;
  final void Function(int) onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 80,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          ...List.generate(files.length, (i) => _StagedThumb(
            file: files[i],
            onRemove: () => onRemove(i),
          )),
          if (onAdd != null)
            GestureDetector(
              onTap: onAdd,
              child: Container(
                width: 72,
                height: 72,
                margin: const EdgeInsets.only(right: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(Icons.add_a_photo_outlined,
                    color: AppColors.textSecondary, size: 28),
              ),
            ),
        ],
      ),
    );
  }
}

class _StagedThumb extends StatefulWidget {
  const _StagedThumb({required this.file, required this.onRemove});
  final XFile file;
  final VoidCallback onRemove;

  @override
  State<_StagedThumb> createState() => _StagedThumbState();
}

class _StagedThumbState extends State<_StagedThumb> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    widget.file.readAsBytes().then((b) {
      if (mounted) setState(() => _bytes = b);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 72,
          height: 72,
          margin: const EdgeInsets.only(right: AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.border,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          clipBehavior: Clip.antiAlias,
          child: _bytes != null
              ? Image.memory(_bytes!, fit: BoxFit.cover)
              : const Center(
                  child: SizedBox(width: 20, height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))),
        ),
        Positioned(
          top: -6,
          right: 2,
          child: GestureDetector(
            onTap: widget.onRemove,
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: Colors.black87,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close, color: Colors.white, size: 12),
            ),
          ),
        ),
      ],
    );
  }
}
