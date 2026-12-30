import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/enquiry_model.dart';
import '../../../data/repositories/enquiry_repository.dart';

class EnquiriesScreen extends StatefulWidget {
  const EnquiriesScreen({super.key});

  @override
  State<EnquiriesScreen> createState() => _EnquiriesScreenState();
}

class _EnquiriesScreenState extends State<EnquiriesScreen> {
  List<EnquiryModel> _enquiries = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    final result = await context.read<EnquiryRepository>().getEnquiries();
    result.fold(
      (f) => setState(() { _error = f.message; _loading = false; }),
      (list) => setState(() { _enquiries = list; _loading = false; }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        automaticallyImplyLeading: false,
        title: const Text('My Enquiries', style: TextStyle(color: Colors.white)),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _enquiries.isEmpty
                      ? ListView(
                          children: [
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.6,
                              child: const EmptyView(
                                title: 'No enquiries yet',
                                message: 'Browse services and request a quote to get started.',
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          itemCount: _enquiries.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (_, i) =>
                              _EnquiryCard(enquiry: _enquiries[i]),
                        ),
                ),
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
              _InfoRow(
                  icon: Icons.calendar_today_outlined,
                  text: _fmtDate(enquiry.createdAt!)),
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
            style: const TextStyle(
                color: AppColors.textSecondary, fontSize: 12),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
