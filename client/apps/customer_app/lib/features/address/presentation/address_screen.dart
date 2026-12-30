import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../data/models/catalogue_model.dart';
import '../../../data/models/customer_model.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/customer_repository.dart';
import '../../payment/presentation/payment_screen.dart';

class AddressScreen extends StatefulWidget {
  const AddressScreen({super.key, required this.service});
  final ServiceModel service;

  @override
  State<AddressScreen> createState() => _AddressScreenState();
}

class _AddressScreenState extends State<AddressScreen> {
  List<AddressModel> _addresses = [];
  AddressModel? _selected;
  bool _loadingAddresses = true;
  bool _showForm = false;
  DateTime? _scheduledAt;
  final List<XFile> _pickedFiles = [];
  String? _dateError;
  String? _addressError;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    final res = await context.read<CustomerRepository>().getAddresses();
    res.fold(
      (_) => setState(() => _loadingAddresses = false),
      (list) => setState(() {
        _addresses = list;
        _selected = list.where((a) => a.isDefault).firstOrNull ?? list.firstOrNull;
        _loadingAddresses = false;
      }),
    );
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
    );
    if (date == null || !mounted) return;

    final isToday = date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
    final initialTime = isToday
        ? TimeOfDay(hour: now.hour, minute: now.minute)
        : const TimeOfDay(hour: 10, minute: 0);

    final time = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );
    if (time == null || !mounted) return;

    final combined = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (combined.isBefore(now)) {
      setState(() => _dateError = 'Please select a future time');
      return;
    }
    setState(() {
      _scheduledAt = combined;
      _dateError = null;
    });
  }

  Future<void> _pickPhoto() async {
    if (_pickedFiles.length >= 5) return;
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file != null) setState(() => _pickedFiles.add(file));
  }

  Future<void> _book() async {
    bool valid = true;
    if (_scheduledAt == null) {
      setState(() => _dateError = 'Please select a date and time');
      valid = false;
    }
    if (_selected == null && _addresses.isNotEmpty) {
      setState(() => _addressError = 'Please select a service address');
      valid = false;
    }
    if (_addresses.isEmpty) {
      setState(() => _addressError = 'Please add at least one address');
      valid = false;
    }
    if (!valid) return;
    final repo = context.read<BookingRepository>();
    final result = await repo.createBooking(
      serviceId: widget.service.id,
      scheduledAt: _scheduledAt!.toUtc().toIso8601String(),
      addressText: _selected!.displayText,
      city: _selected!.city ?? '',
    );
    if (!mounted) return;
    if (result.isLeft()) {
      result.fold(
        (f) => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
        ),
        (_) {},
      );
    } else {
      final booking = result.getRight().toNullable()!;
      await _onBookingCreated(booking.id);
    }
  }

  Future<void> _onBookingCreated(String bookingId) async {
    final repo = context.read<BookingRepository>();
    for (final file in _pickedFiles) {
      await repo.uploadMedia(bookingId, file);
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => PaymentScreen(bookingId: bookingId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        leading: BackButton(color: Colors.white),
        title: const Text('Confirm booking', style: TextStyle(color: Colors.white)),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loadingAddresses
                ? const LoadingView()
                : ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      // Service summary
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.build_outlined,
                                color: AppColors.accent),
                            const SizedBox(width: AppSpacing.sm),
                            Text(widget.service.name,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Date & time
                      const _SectionHeader('Date & time *'),
                      const SizedBox(height: AppSpacing.sm),
                      GestureDetector(
                        onTap: _pickDateTime,
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusMd),
                            border: Border.all(
                                color: _dateError != null
                                    ? AppColors.error
                                    : _scheduledAt != null
                                        ? AppColors.secondary
                                        : AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.event_outlined,
                                  color: _dateError != null
                                      ? AppColors.error
                                      : AppColors.secondary),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                _scheduledAt != null
                                    ? _fmtDateTime(_scheduledAt!)
                                    : 'Select date & time',
                                style: TextStyle(
                                    color: _scheduledAt != null
                                        ? AppColors.primary
                                        : AppColors.textHint,
                                    fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_dateError != null) ...[
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(_dateError!,
                              style: const TextStyle(
                                  color: AppColors.error, fontSize: 12)),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),

                      // Address
                      const _SectionHeader('Service address *'),
                      const SizedBox(height: AppSpacing.sm),
                      if (_addresses.isEmpty)
                        const Text('No saved addresses. Add one below.',
                            style: TextStyle(color: AppColors.textSecondary))
                      else
                        ..._addresses.map((a) => _AddressTile(
                              address: a,
                              selected: _selected?.id == a.id,
                              onTap: () => setState(() {
                                _selected = a;
                                _addressError = null;
                              }),
                            )),
                      if (_addressError != null) ...[
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(_addressError!,
                              style: const TextStyle(
                                  color: AppColors.error, fontSize: 12)),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.add_location_alt_outlined),
                        label: const Text('Add new address'),
                        onPressed: () => setState(() => _showForm = !_showForm),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.secondary,
                          side: const BorderSide(color: AppColors.secondary),
                          shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusMd)),
                        ),
                      ),
                      if (_showForm) ...[
                        const SizedBox(height: AppSpacing.md),
                        _AddAddressForm(onSaved: (a) {
                          setState(() {
                            _addresses.add(a);
                            _selected = a;
                            _showForm = false;
                          });
                        }),
                      ],
                      const SizedBox(height: AppSpacing.lg),

                      // Photos
                      const _SectionHeader('Photos (optional)'),
                      const SizedBox(height: 4),
                      const Text(
                        'Upload photos of the work area to help the technician (max 5)',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _StagedPhotoRow(
                        files: _pickedFiles,
                        onAdd: _pickedFiles.length < 5 ? _pickPhoto : null,
                        onRemove: (int i) => setState(() => _pickedFiles.removeAt(i)),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
          ),
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: AppButton(label: 'Confirm & book', onPressed: _book),
          ),
        ],
      ),
    );
  }

  static String _fmtDateTime(DateTime dt) {
    final months = ['Jan','Feb','Mar','Apr','May','Jun',
                    'Jul','Aug','Sep','Oct','Nov','Dec'];
    final h = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    final ap = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $h:$m $ap';
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 16,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          text.toUpperCase(),
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _AddressTile extends StatelessWidget {
  const _AddressTile(
      {required this.address, required this.selected, required this.onTap});
  final AddressModel address;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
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
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: selected ? AppColors.secondary : AppColors.textHint,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(address.label,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary)),
                      if (address.isDefault) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.successTint,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusCircle),
                          ),
                          child: const Text('Default',
                              style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.success,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(address.displayText,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddAddressForm extends StatefulWidget {
  const _AddAddressForm({required this.onSaved});
  final void Function(AddressModel) onSaved;

  @override
  State<_AddAddressForm> createState() => _AddAddressFormState();
}

class _AddAddressFormState extends State<_AddAddressForm> {
  final _formKey = GlobalKey<FormState>();
  final _line1Ctrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  String _label = 'Home';
  bool _saving = false;

  @override
  void dispose() {
    _line1Ctrl.dispose();
    _landmarkCtrl.dispose();
    _areaCtrl.dispose();
    _cityCtrl.dispose();
    _pincodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final draft = AddressModel(
      id: '',
      label: _label,
      line1: _line1Ctrl.text.trim(),
      landmark: _landmarkCtrl.text.trim().isEmpty ? null : _landmarkCtrl.text.trim(),
      area: _areaCtrl.text.trim().isEmpty ? null : _areaCtrl.text.trim(),
      city: _cityCtrl.text.trim().isEmpty ? null : _cityCtrl.text.trim(),
      pincode: _pincodeCtrl.text.trim().isEmpty ? null : _pincodeCtrl.text.trim(),
    );
    final repo = context.read<CustomerRepository>();
    final result = await repo.addAddress(draft);
    setState(() => _saving = false);
    if (!mounted) return;
    result.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
      ),
      (saved) => widget.onSaved(saved),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Label chips
          Wrap(
            spacing: AppSpacing.sm,
            children: ['Home', 'Work', 'Shop', 'Office', 'Other'].map((l) {
              final sel = l == _label;
              return ChoiceChip(
                label: Text(l),
                selected: sel,
                onSelected: (_) => setState(() => _label = l),
                selectedColor: AppColors.secondary,
                labelStyle: TextStyle(
                    color: sel ? Colors.white : AppColors.textPrimary),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.sm),
          _field(_line1Ctrl, 'Address line 1 *', required: true),
          const SizedBox(height: AppSpacing.sm),
          _field(_landmarkCtrl, 'Landmark (optional)'),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(child: _field(_areaCtrl, 'Area (optional)')),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _field(_cityCtrl, 'City (optional)')),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _field(_pincodeCtrl, 'Pincode (optional)',
              inputType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(6)]),
          const SizedBox(height: AppSpacing.sm),
          AppButton(label: 'Save address', isLoading: _saving, onPressed: _save),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String hint, {
    bool required = false,
    TextInputType inputType = TextInputType.text,
    List<TextInputFormatter> inputFormatters = const [],
  }) {
    return TextFormField(
      controller: ctrl,
      keyboardType: inputType,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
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
            const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
      ),
      validator: required
          ? (v) => (v == null || v.trim().isEmpty) ? 'Please enter your address' : null
          : null,
    );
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
                  border: Border.all(color: AppColors.border, style: BorderStyle.solid),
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
