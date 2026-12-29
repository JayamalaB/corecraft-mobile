import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/booking_model.dart';
import '../../../data/models/enquiry_model.dart';
import '../cubit/bookings_cubit.dart';
import '../cubit/bookings_state.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 4, vsync: this);
    context.read<BookingsCubit>().load();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        title: const Text('My bookings', style: TextStyle(color: Colors.white)),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: AppColors.accent,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(text: 'Active'),
            Tab(text: 'Completed'),
            Tab(text: 'Cancelled'),
            Tab(text: 'Enquiries'),
          ],
        ),
      ),
      body: BlocBuilder<BookingsCubit, BookingsState>(
        builder: (context, state) {
          return switch (state) {
            BookingsInitial() || BookingsLoading() => const LoadingView(),
            BookingsError(:final message) => ErrorView(
                message: message,
                onRetry: () => context.read<BookingsCubit>().load()),
            BookingsLoaded(:final active, :final completed, :final cancelled, :final enquiries) =>
              TabBarView(
                controller: _tab,
                children: [
                  _BookingList(bookings: active, emptyTitle: 'No active bookings'),
                  _BookingList(bookings: completed, emptyTitle: 'No completed bookings'),
                  _BookingList(bookings: cancelled, emptyTitle: 'No cancelled bookings'),
                  _EnquiryList(enquiries: enquiries),
                ],
              ),
          };
        },
      ),
    );
  }
}

class _BookingList extends StatelessWidget {
  const _BookingList({required this.bookings, required this.emptyTitle});
  final List<BookingModel> bookings;
  final String emptyTitle;

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return EmptyView(title: emptyTitle);
    }
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: bookings.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, i) => _BookingCard(booking: bookings[i]),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking});
  final BookingModel booking;

  static String _fmtDate(DateTime dt) {
    final months = ['Jan','Feb','Mar','Apr','May','Jun',
                    'Jul','Aug','Sep','Oct','Nov','Dec'];
    final local = dt.toLocal();
    final h = local.hour > 12 ? local.hour - 12 : (local.hour == 0 ? 12 : local.hour);
    final m = local.minute.toString().padLeft(2, '0');
    final ampm = local.hour >= 12 ? 'PM' : 'AM';
    return '${local.day} ${months[local.month - 1]} ${local.year}, $h:$m $ampm';
  }

  StatusChipVariant _statusVariant(String status) => switch (status) {
        'pending' => StatusChipVariant.warning,
        'assigned' || 'in_progress' => StatusChipVariant.info,
        'completed' => StatusChipVariant.success,
        'cancelled' => StatusChipVariant.error,
        _ => StatusChipVariant.info,
      };

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/bookings/${booking.id}'),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    booking.service?.name ?? 'Service',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: AppColors.textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                StatusChip(
                  label: booking.statusLabel,
                  variant: _statusVariant(booking.status),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _InfoRow(
              icon: Icons.confirmation_number_outlined,
              text: booking.code,
            ),
            const SizedBox(height: AppSpacing.xs),
            _InfoRow(
              icon: Icons.calendar_today_outlined,
              text: _fmtDate(booking.scheduledAt),
            ),
            if (booking.addressText != null) ...[
              const SizedBox(height: AppSpacing.xs),
              _InfoRow(
                icon: Icons.location_on_outlined,
                text: booking.addressText!,
              ),
            ],
            const Divider(height: AppSpacing.lg, color: AppColors.border),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '₹${booking.total.toStringAsFixed(0)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.primary),
                ),
                if (booking.isCompleted && booking.paymentStatus != 'paid')
                  const Text(
                    'Payment pending',
                    style: TextStyle(
                        color: AppColors.warning,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                const Icon(Icons.chevron_right,
                    color: AppColors.textSecondary, size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Enquiry list ─────────────────────────────────────────────────────────────

class _EnquiryList extends StatelessWidget {
  const _EnquiryList({required this.enquiries});
  final List<EnquiryModel> enquiries;

  @override
  Widget build(BuildContext context) {
    if (enquiries.isEmpty) return const EmptyView(title: 'No enquiries yet');
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: enquiries.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, i) => _EnquiryCard(enquiry: enquiries[i]),
    );
  }
}

class _EnquiryCard extends StatelessWidget {
  const _EnquiryCard({required this.enquiry});
  final EnquiryModel enquiry;

  static String _fmtDate(DateTime dt) {
    final months = ['Jan','Feb','Mar','Apr','May','Jun',
                    'Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  static StatusChipVariant _variant(String status) => switch (status) {
    'quoted'   => StatusChipVariant.info,
    'accepted' => StatusChipVariant.success,
    'closed'   => StatusChipVariant.error,
    _          => StatusChipVariant.warning,
  };

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/quotation/${enquiry.id}'),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    enquiry.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: AppColors.textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                StatusChip(
                  label: enquiry.statusLabel,
                  variant: _variant(enquiry.status),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _InfoRow(icon: Icons.confirmation_number_outlined, text: enquiry.code),
            if (enquiry.serviceName != null) ...[
              const SizedBox(height: AppSpacing.xs),
              _InfoRow(icon: Icons.build_circle_outlined, text: enquiry.serviceName!),
            ],
            if (enquiry.createdAt != null) ...[
              const SizedBox(height: AppSpacing.xs),
              _InfoRow(icon: Icons.calendar_today_outlined, text: _fmtDate(enquiry.createdAt!)),
            ],
            const Divider(height: AppSpacing.lg, color: AppColors.border),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  enquiry.pendingQuotes.isNotEmpty
                      ? '${enquiry.pendingQuotes.length} quote(s) waiting'
                      : enquiry.approvedQuote != null
                          ? '₹${enquiry.approvedQuote!.amount.toStringAsFixed(0)} approved'
                          : 'No quotes yet',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: enquiry.pendingQuotes.isNotEmpty
                          ? AppColors.accent
                          : AppColors.textSecondary),
                ),
                const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
