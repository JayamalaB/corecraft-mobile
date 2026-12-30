import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/di.dart';
import '../../shared/refresh.dart';
import '../../shared/widgets/partner_ui.dart';
import '../../shared/widgets/saved_data_banner.dart';
import '../jobs/presentation/job_format.dart';
import 'enquiries_store.dart';

/// "Enquiries" tab inside My jobs: customer requests for a quote that match the partner's
/// skills / categories (any city, decided 30 Dec), and the partner's own quotes.
// TODO(quotes): "Send quote" (adds the partner's quote to the enquiry) — next step.
class EnquiriesTab extends StatefulWidget {
  const EnquiriesTab({super.key});

  @override
  State<EnquiriesTab> createState() => _EnquiriesTabState();
}

class _EnquiriesTabState extends State<EnquiriesTab> {
  final EnquiriesStore _store = getIt<EnquiriesStore>();

  @override
  void initState() {
    super.initState();
    // After the first frame, so listeners are never notified in the middle of a build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _store.load());
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        if (_store.state == EnquiriesLoadState.idle || (_store.state == EnquiriesLoadState.loading && _store.enquiries.isEmpty)) {
          return const Center(child: CircularProgressIndicator());
        }
        // Full error page only when there is nothing to show; otherwise keep the list.
        if (_store.state == EnquiriesLoadState.error && _store.enquiries.isEmpty) {
          return EmptyView(
            icon: Icons.cloud_off_outlined,
            title: "Couldn't load enquiries",
            message: _store.errorMessage ?? 'Please try again.',
            actionLabel: 'Try again',
            action: () => _store.load(force: true),
          );
        }
        final fresh = _store.newEnquiries;
        final mine = _store.myQuotes;
        return RefreshIndicator(
          onRefresh: () => refreshOrTell(context, () => _store.load(force: true), gotFresh: () => _store.isFresh),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.md + 4),
            children: [
              if (_store.savedAt != null) ...[
                SavedDataBanner(savedAt: _store.savedAt!, onRetry: () => _store.load(force: true)),
                const SizedBox(height: AppSpacing.md),
              ],
              if (!_store.canQuote) ...[
                const _Notice('Go online to see new enquiries from customers near you.'),
                const SizedBox(height: AppSpacing.md),
              ],
              if (_store.canQuote) ...[
                SectionTitle('New enquiries (${fresh.length})'),
                const SizedBox(height: AppSpacing.sm),
                if (fresh.isEmpty)
                  Text(
                    'No new enquiries for your skills right now.',
                    style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
                  ),
                for (final e in fresh) ...[
                  _EnquiryCard(enquiry: e),
                  const SizedBox(height: AppSpacing.sm + 4),
                ],
                const SizedBox(height: AppSpacing.md),
              ],
              SectionTitle('My quotes (${mine.length})'),
              const SizedBox(height: AppSpacing.sm),
              if (mine.isEmpty)
                Text(
                  'Quotes you send to customers appear here.',
                  style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
                ),
              for (final e in mine) ...[
                _EnquiryCard(enquiry: e),
                const SizedBox(height: AppSpacing.sm + 4),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.warningTint, borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
      child: Text(text, style: GoogleFonts.inter(fontSize: 13.5, color: const Color(0xFF8A4B00))),
    );
  }
}

/// "Pending" / "Customer chose you" / "Not chosen" for a sent quote.
(String, Color, Color) _answerStyle(QuoteAnswer answer) => switch (answer) {
      QuoteAnswer.approved => ('Customer chose you', const Color(0xFF15803D), AppColors.successTint),
      QuoteAnswer.rejected => ('Not chosen', AppColors.error, AppColors.error.withValues(alpha: 0.1)),
      QuoteAnswer.pending => ('Waiting for customer', const Color(0xFF8A4B00), AppColors.warningTint),
    };

class _EnquiryCard extends StatelessWidget {
  const _EnquiryCard({required this.enquiry});

  final Enquiry enquiry;

  @override
  Widget build(BuildContext context) {
    final e = enquiry;
    final quote = e.myQuote;
    return PartnerCard(
      onTap: () => showEnquiryDetails(context, e),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  [e.code, if (e.service != null) e.service!].join(' · '),
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                ),
              ),
              if (quote != null)
                () {
                  final (label, fg, bg) = _answerStyle(quote.answer);
                  return PillTag(label: label, fontSize: 12, background: bg, foreground: fg);
                }(),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            e.title,
            style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            [
              if (e.city != null) e.city!,
              if (e.createdAt != null) JobFormat.shortDay(e.createdAt!),
              quote != null
                  ? 'Your quote ${formatRupees(quote.amount)}'
                  : (e.quoteCount == 0 ? 'No quotes yet' : '${e.quoteCount} ${e.quoteCount == 1 ? 'quote' : 'quotes'} so far'),
            ].join(' · '),
            style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet with the whole enquiry and the partner's quote (read only for now).
Future<void> showEnquiryDetails(BuildContext context, Enquiry e) {
  final quote = e.myQuote;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              [e.code, if (e.service != null) e.service!].join(' · '),
              style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 4),
            Text(e.title, style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w600, color: AppColors.primary)),
            const SizedBox(height: AppSpacing.sm),
            if (e.description != null) ...[
              Text(e.description!, style: GoogleFonts.inter(fontSize: 15, height: 1.45, color: AppColors.textPrimary)),
              const SizedBox(height: AppSpacing.sm),
            ],
            Text(
              [
                if (e.city != null) e.city!,
                if (e.createdAt != null) 'Posted ${JobFormat.day(e.createdAt!)}',
                if (e.mediaCount > 0) '${e.mediaCount} ${e.mediaCount == 1 ? 'photo' : 'photos'}',
              ].join(' · '),
              style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            if (quote != null)
              PartnerCard(
                color: AppColors.primaryTint,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Your quote: ${formatRupees(quote.amount)}'
                            '${quote.etaDays != null ? ' · ${quote.etaDays} ${quote.etaDays == 1 ? 'day' : 'days'}' : ''}',
                            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                          ),
                        ),
                        () {
                          final (label, fg, bg) = _answerStyle(quote.answer);
                          return PillTag(label: label, fontSize: 12, background: bg, foreground: fg);
                        }(),
                      ],
                    ),
                    if (quote.message != null) ...[
                      const SizedBox(height: 4),
                      Text(quote.message!, style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary)),
                    ],
                  ],
                ),
              )
            else
              Text(
                e.quoteCount == 0
                    ? 'No partner has sent a quote yet. Sending quotes from the app is coming soon.'
                    : '${e.quoteCount} ${e.quoteCount == 1 ? 'partner has' : 'partners have'} sent a quote. '
                        'Sending quotes from the app is coming soon.',
                style: GoogleFonts.inter(fontSize: 13.5, height: 1.45, color: AppColors.textSecondary),
              ),
          ],
        ),
      ),
    ),
  );
}
