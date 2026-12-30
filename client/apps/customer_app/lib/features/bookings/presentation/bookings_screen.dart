import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/booking_model.dart';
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
    _tab = TabController(length: 3, vsync: this);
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
            BookingsLoaded(:final active, :final completed, :final cancelled) =>
              TabBarView(
                controller: _tab,
                children: [
                  _BookingList(bookings: active, emptyTitle: 'No active bookings',
                      onRefresh: () => context.read<BookingsCubit>().load()),
                  _BookingList(bookings: completed, emptyTitle: 'No completed bookings',
                      onRefresh: () => context.read<BookingsCubit>().load()),
                  _BookingList(bookings: cancelled, emptyTitle: 'No cancelled bookings',
                      onRefresh: () => context.read<BookingsCubit>().load()),
                ],
              ),
          };
        },
      ),
    );
  }
}

class _BookingList extends StatelessWidget {
  const _BookingList({
    required this.bookings,
    required this.emptyTitle,
    required this.onRefresh,
  });
  final List<BookingModel> bookings;
  final String emptyTitle;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: bookings.isEmpty
          ? ListView(
              children: [
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.55,
                  child: EmptyView(
                    icon: Icons.event_note_outlined,
                    title: emptyTitle,
                    message: 'Your bookings will appear here.',
                  ),
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: bookings.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (_, i) => _BookingCard(booking: bookings[i]),
            ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking});
  final BookingModel booking;

  static const _shadow = BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.all(Radius.circular(AppSpacing.radiusMd)),
    boxShadow: [BoxShadow(color: Color(0x0D0E2A6D), blurRadius: 10, offset: Offset(0, 3))],
  );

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
        decoration: _shadow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryTint,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.home_repair_service_outlined,
                      color: AppColors.secondary, size: 20),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        booking.service?.name ?? 'Service',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppColors.textPrimary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(booking.code,
                          style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textHint,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
                StatusChip(
                  label: booking.statusLabel,
                  variant: _statusVariant(booking.status),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: AppSpacing.sm),
            _InfoRow(icon: Icons.event_outlined, text: _fmtDate(booking.scheduledAt)),
            if (booking.addressText != null) ...[
              const SizedBox(height: AppSpacing.xs),
              _InfoRow(icon: Icons.location_on_outlined, text: booking.addressText!),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '₹${booking.total.toStringAsFixed(0)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: AppColors.secondary),
                ),
                if (booking.isCompleted && booking.paymentStatus != 'paid')
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.warningTint,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusCircle),
                    ),
                    child: const Text('Payment pending',
                        style: TextStyle(
                            color: AppColors.warning,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  )
                else
                  const Icon(Icons.chevron_right, color: AppColors.textHint, size: 18),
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
