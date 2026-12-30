import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../data/models/enquiry_model.dart';
import '../../../data/repositories/enquiry_repository.dart';
import '../../../widgets/media_section.dart';

class QuotationScreen extends StatefulWidget {
  const QuotationScreen({super.key, required this.enquiryId});
  final String enquiryId;

  @override
  State<QuotationScreen> createState() => _QuotationScreenState();
}

class _QuotationScreenState extends State<QuotationScreen> {
  EnquiryModel? _enquiry;
  bool _loading = true;
  String? _error;
  bool _responding = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    final result = await context.read<EnquiryRepository>().getEnquiry(widget.enquiryId);
    result.fold(
      (f) => setState(() { _error = f.message; _loading = false; }),
      (e) => setState(() { _enquiry = e; _loading = false; }),
    );
  }

  Future<void> _respond(String quoteId, String action) async {
    final note = action == 'request_changes'
        ? await _askForNote()
        : null;
    if (action == 'request_changes' && note == null) return;

    setState(() => _responding = true);
    final result = await context.read<EnquiryRepository>().respondToQuote(
      enquiryId: widget.enquiryId,
      quoteId: quoteId,
      action: action,
      note: note,
    );
    setState(() => _responding = false);
    if (!mounted) return;
    result.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
      ),
      (_) {
        _load();
        if (action == 'approved') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Quote approved! Booking created.'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      },
    );
  }

  Future<String?> _askForNote() async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request changes'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Describe what changes you need...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Submit'),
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
        title: const Text('Quotation', style: TextStyle(color: Colors.white)),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    final e = _enquiry!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          // Enquiry summary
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
                      child: Text(e.serviceName ?? e.title ?? '—',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16)),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    StatusChip(
                      label: e.statusLabel,
                      variant: _statusVariant(e.status),
                    ),
                  ],
                ),
                if (e.description != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(e.description!,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 13)),
                ],
                if (e.code != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text('Ref: ${e.code}',
                      style: const TextStyle(
                          color: AppColors.accent, fontSize: 12)),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Photos
          MediaSection(
            mediaUrls: e.media,
            readOnly: e.status == 'closed',
            onUpload: (XFile file) async {
              final result = await context.read<EnquiryRepository>().uploadMedia(e.id, file);
              result.fold(
                (f) => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
                ),
                (_) => _load(),
              );
            },
            onRemove: (String url) async {
              final result = await context.read<EnquiryRepository>().removeMedia(e.id, url);
              result.fold(
                (f) => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(f.message), backgroundColor: AppColors.error),
                ),
                (_) => _load(),
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),

          // Approved quote
          if (e.approvedQuote != null) ...[
            const _SectionHeader('Approved quote'),
            const SizedBox(height: AppSpacing.sm),
            _QuoteCard(
              quote: e.approvedQuote!,
              approved: true,
              onApprove: null,
              onReject: null,
              onChanges: null,
              responding: false,
            ),
            const SizedBox(height: AppSpacing.lg),
          ],

          // Pending quotes
          if (e.pendingQuotes.isNotEmpty) ...[
            const _SectionHeader('Quotes received'),
            const SizedBox(height: AppSpacing.sm),
            ...e.pendingQuotes.map((q) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _QuoteCard(
                quote: q,
                approved: false,
                onApprove: _responding ? null : () => _respond(q.id, 'approve'),
                onReject: _responding ? null : () => _respond(q.id, 'reject'),
                onChanges: _responding ? null : () => _respond(q.id, 'request_changes'),
                responding: _responding,
              ),
            )),
          ],

          if (e.quotes.isEmpty)
            const EmptyView(
              title: 'No quotes yet',
              message: 'Our team is reviewing your request and will send a quote shortly.',
            ),
        ],
      ),
    );
  }

  static StatusChipVariant _statusVariant(String? status) {
    switch (status) {
      case 'approved': return StatusChipVariant.success;
      case 'rejected': return StatusChipVariant.error;
      case 'quote_sent': return StatusChipVariant.info;
      default: return StatusChipVariant.warning;
    }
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

class _QuoteCard extends StatelessWidget {
  const _QuoteCard({
    required this.quote,
    required this.approved,
    required this.onApprove,
    required this.onReject,
    required this.onChanges,
    required this.responding,
  });
  final QuoteModel quote;
  final bool approved;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onChanges;
  final bool responding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: approved
            ? Border.all(color: AppColors.success, width: 2)
            : null,
        boxShadow: approved
            ? null
            : const [
                BoxShadow(
                  color: Color(0x0D0E2A6D),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (quote.professionalName != null)
                    Text(quote.professionalName!,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary)),
                  if (quote.etaDays != null)
                    Text('ETA: ${quote.etaDays} day(s)',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
              Text('₹${quote.amount.toStringAsFixed(0)}',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.secondary)),
            ],
          ),

          if (quote.message != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(quote.message!,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 13)),
          ],

          // Line items
          if (quote.lineItems.isNotEmpty) ...[
            const Divider(height: AppSpacing.lg),
            const Text('Breakdown',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary)),
            const SizedBox(height: AppSpacing.sm),
            ...quote.lineItems.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Expanded(child: Text('${item.name} × ${item.qty}',
                      style: const TextStyle(fontSize: 13))),
                  Text('₹${item.total.toStringAsFixed(0)}',
                      style: const TextStyle(fontSize: 13)),
                ],
              ),
            )),
          ],

          if (quote.validTill != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text('Valid till: ${_fmtDate(quote.validTill)}',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary,
                    fontStyle: FontStyle.italic)),
          ],

          if (!approved) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: responding ? null : onChanges,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm)),
                    ),
                    child: const Text('Request changes', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton(
                    onPressed: responding ? null : onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm)),
                    ),
                    child: const Text('Decline', style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: ElevatedButton(
                    onPressed: responding ? null : onApprove,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.radiusSm)),
                    ),
                    child: const Text('Approve', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ] else
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.successTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCircle),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_outline, size: 14, color: AppColors.success),
                    SizedBox(width: 4),
                    Text('Approved',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _fmtDate(DateTime? dt) {
    if (dt == null) return '—';
    final months = ['Jan','Feb','Mar','Apr','May','Jun',
                    'Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }
}
