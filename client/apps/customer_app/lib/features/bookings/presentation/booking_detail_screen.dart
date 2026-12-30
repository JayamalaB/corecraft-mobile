import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:image_picker/image_picker.dart';

import '../../../data/models/booking_model.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../widgets/media_section.dart';
import '../../payment/presentation/payment_screen.dart';
import '../../review/presentation/review_screen.dart';

class BookingDetailScreen extends StatefulWidget {
  const BookingDetailScreen({super.key, required this.bookingId});
  final String bookingId;

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  BookingModel? _booking;
  bool _loading = true;
  String? _error;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    final result = await context.read<BookingRepository>().getBooking(widget.bookingId);
    result.fold(
      (f) => setState(() { _error = f.message; _loading = false; }),
      (b) => setState(() { _booking = b; _loading = false; }),
    );
  }

  Future<void> _cancel() async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel booking?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Please provide a reason for cancellation.'),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'e.g. Change of plans',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () {
              final r = reasonCtrl.text.trim();
              Navigator.pop(ctx, r.isEmpty ? 'Cancelled by customer' : r);
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Yes, cancel'),
          ),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    setState(() => _cancelling = true);
    final result = await context.read<BookingRepository>().cancelBooking(widget.bookingId, reason);
    setState(() => _cancelling = false);
    if (!mounted) return;
    result.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
      ),
      (_) => _load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        leading: BackButton(color: Colors.white),
        title: Text(
          _booking?.code ?? 'Booking detail',
          style: const TextStyle(color: Colors.white),
        ),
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
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          // Status card
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(b.service?.name ?? '—',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16)),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    StatusChip(
                      label: b.statusLabel,
                      variant: _statusVariant(b.status),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(b.code,
                    style: const TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w500)),
                if (b.scheduledAt != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.event_outlined,
                          size: 14, color: Colors.white70),
                      const SizedBox(width: 4),
                      Text(_fmtDateTime(b.scheduledAt),
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ],
                if (b.addressText != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 14, color: Colors.white70),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(b.addressText!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Professional info
          if (b.professional != null) ...[
            const _SectionHeader('Assigned professional'),
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusMd)),
                boxShadow: [BoxShadow(color: Color(0x0D0E2A6D), blurRadius: 10, offset: Offset(0, 3))],
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.primaryTint,
                    child: Text(
                      (b.professional!.name.isNotEmpty
                              ? b.professional!.name[0]
                              : '?')
                          .toUpperCase(),
                      style: const TextStyle(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.professional!.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary)),
                        if (b.professional!.phone != null)
                          Text(b.professional!.phone!,
                              style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13)),
                        if (b.professional!.ratingAvg != null)
                          Row(
                            children: [
                              const Icon(Icons.star_rounded,
                                  size: 14, color: AppColors.accent),
                              const SizedBox(width: 2),
                              Text(b.professional!.ratingAvg!.toStringAsFixed(1),
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary)),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],

          // Amount
          if (b.total > 0) ...[
            const _SectionHeader('Payment'),
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusMd)),
                boxShadow: [BoxShadow(color: Color(0x0D0E2A6D), blurRadius: 10, offset: Offset(0, 3))],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total amount',
                      style: TextStyle(color: AppColors.textSecondary)),
                  Text('₹${b.total.toStringAsFixed(0)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                          color: AppColors.secondary)),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],

          // Photos
          MediaSection(
            mediaUrls: b.media,
            readOnly: b.isCancelled,
            onUpload: (XFile file) async {
              final result = await context.read<BookingRepository>().uploadMedia(b.id, file);
              result.fold(
                (f) => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
                ),
                (_) => _load(),
              );
            },
            onRemove: (String url) async {
              final result = await context.read<BookingRepository>().removeMedia(b.id, url);
              result.fold(
                (f) => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
                ),
                (_) => _load(),
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),

          // Timeline
          if (b.timeline.isNotEmpty) ...[
            const _SectionHeader('Activity'),
            const SizedBox(height: AppSpacing.sm),
            ...b.timeline.asMap().entries.map((entry) {
              final isLast = entry.key == b.timeline.length - 1;
              final e = entry.value;
              return _TimelineTile(
                entry: e,
                isLast: isLast,
              );
            }),
            const SizedBox(height: AppSpacing.lg),
          ],

          // Actions
          if (b.isActive) ...[
            if (b.status == 'pending' || b.status == 'assigned')
              AppButton(
                label: 'Cancel booking',
                isLoading: _cancelling,
                onPressed: _cancel,
                variant: AppButtonVariant.outline,
              ),
            if (b.status == 'completed' && b.paymentStatus != 'paid') ...[
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Pay now',
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PaymentScreen(bookingId: b.id),
                  ),
                ),
              ),
            ],
          ],

          if (b.isCompleted && b.professional != null && !b.hasReview) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Write a review',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ReviewScreen(bookingId: b.id),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  static StatusChipVariant _statusVariant(String? status) {
    switch (status) {
      case 'completed': return StatusChipVariant.success;
      case 'cancelled': return StatusChipVariant.error;
      case 'in_progress': return StatusChipVariant.info;
      default: return StatusChipVariant.warning;
    }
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3, height: 16,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({required this.entry, required this.isLast});
  final TimelineEntryModel entry;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: const BoxDecoration(
                    color: AppColors.secondary,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                  left: AppSpacing.sm,
                  bottom: isLast ? 0 : AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      (entry.note != null && entry.note!.isNotEmpty)
                          ? entry.note!
                          : _statusLabel(entry.status),
                      style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary)),
                  Text(_fmtDate(entry.at),
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _fmtDate(DateTime dt) {
    final months = ['Jan','Feb','Mar','Apr','May','Jun',
                    'Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  static String _statusLabel(String status) => switch (status) {
    'pending'     => 'Booking created',
    'assigned'    => 'Technician assigned',
    'in_progress' => 'Work in progress',
    'completed'   => 'Work completed',
    'cancelled'   => 'Booking cancelled',
    _             => status,
  };
}
