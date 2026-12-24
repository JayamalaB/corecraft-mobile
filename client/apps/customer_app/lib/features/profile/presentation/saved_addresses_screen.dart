import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/customer_model.dart';
import '../../../data/repositories/customer_repository.dart';

class SavedAddressesScreen extends StatefulWidget {
  const SavedAddressesScreen({super.key});

  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  List<AddressModel>? _addresses;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    final result = await context.read<CustomerRepository>().getAddresses();
    if (!mounted) return;
    result.fold(
      (f) => setState(() { _error = f.message; _loading = false; }),
      (list) => setState(() { _addresses = list; _loading = false; }),
    );
  }

  Future<void> _delete(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove address?'),
        content: const Text('This address will be permanently removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await context.read<CustomerRepository>().deleteAddress(id);
    if (!mounted) return;
    unawaited(_load());
  }

  void _showAddSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => RepositoryProvider.value(
        value: context.read<CustomerRepository>(),
        child: _AddAddressSheet(onSaved: _load),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Saved addresses'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _showAddSheet,
          ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : _addresses == null || _addresses!.isEmpty
                  ? EmptyView(
                      title: 'No addresses saved',
                      message: 'Add an address to speed up booking.',
                      icon: Icons.location_off_outlined,
                      action: _showAddSheet,
                      actionLabel: 'Add address',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: _addresses!.length,
                      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (_, i) {
                        final a = _addresses![i];
                        return _AddressTile(address: a, onDelete: () => _delete(a.id));
                      },
                    ),
    );
  }
}

class _AddressTile extends StatelessWidget {
  const _AddressTile({required this.address, required this.onDelete});
  final AddressModel address;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: address.isDefault ? AppColors.secondary : AppColors.border,
          width: address.isDefault ? 1.5 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: address.isDefault ? AppColors.primaryTint : AppColors.background,
              shape: BoxShape.circle,
            ),
            child: Icon(
              _labelIcon(address.label),
              color: address.isDefault ? AppColors.secondary : AppColors.textHint,
              size: 18,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      address.label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          fontSize: 14),
                    ),
                    if (address.isDefault) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primaryTint,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusCircle),
                        ),
                        child: const Text(
                          'Default',
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.secondary),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  address.displayText,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.textSecondary),
                ),
                if (address.pincode != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    address.pincode!,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textHint),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }

  static IconData _labelIcon(String label) {
    final lower = label.toLowerCase();
    if (lower.contains('home')) return Icons.home_outlined;
    if (lower.contains('work') || lower.contains('office')) return Icons.work_outline;
    return Icons.location_on_outlined;
  }
}

class _AddAddressSheet extends StatefulWidget {
  const _AddAddressSheet({required this.onSaved});
  final VoidCallback onSaved;

  @override
  State<_AddAddressSheet> createState() => _AddAddressSheetState();
}

class _AddAddressSheetState extends State<_AddAddressSheet> {
  final _formKey = GlobalKey<FormState>();
  final _line1 = TextEditingController();
  final _landmark = TextEditingController();
  final _area = TextEditingController();
  final _city = TextEditingController();
  final _pincode = TextEditingController();
  String _label = 'Home';
  bool _isDefault = false;
  bool _loading = false;

  @override
  void dispose() {
    _line1.dispose(); _landmark.dispose(); _area.dispose();
    _city.dispose(); _pincode.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final address = AddressModel(
      id: '',
      label: _label,
      line1: _line1.text.trim(),
      landmark: _landmark.text.trim().isEmpty ? null : _landmark.text.trim(),
      area: _area.text.trim().isEmpty ? null : _area.text.trim(),
      city: _city.text.trim().isEmpty ? null : _city.text.trim(),
      pincode: _pincode.text.trim().isEmpty ? null : _pincode.text.trim(),
      isDefault: _isDefault,
    );
    await context.read<CustomerRepository>().addAddress(address);
    if (!mounted) return;
    Navigator.pop(context);
    widget.onSaved();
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
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Add address',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary)),
                  IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              // Label chips
              Wrap(
                spacing: AppSpacing.sm,
                children: ['Home', 'Work', 'Other'].map((l) {
                  final selected = _label == l;
                  return ChoiceChip(
                    label: Text(l),
                    selected: selected,
                    onSelected: (_) => setState(() => _label = l),
                    selectedColor: AppColors.primaryTint,
                    labelStyle: TextStyle(
                        color: selected ? AppColors.secondary : AppColors.textPrimary,
                        fontWeight: FontWeight.w600),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.sm),
              _field(_line1, 'Address line 1 *', required: true),
              _field(_landmark, 'Landmark'),
              _field(_area, 'Area / locality'),
              _field(_city, 'City'),
              _field(_pincode, 'Pincode'),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Set as default address',
                    style: TextStyle(fontSize: 13)),
                value: _isDefault,
                onChanged: (v) => setState(() => _isDefault = v ?? false),
                activeColor: AppColors.secondary,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Save address',
                isLoading: _loading,
                onPressed: _save,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController ctrl, String hint, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: TextFormField(
        controller: ctrl,
        decoration: InputDecoration(
          hintText: hint,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            borderSide: const BorderSide(color: AppColors.secondary, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
        ),
        validator: required
            ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
            : null,
      ),
    );
  }
}
