import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/di.dart';
import '../../shared/refresh.dart';
import '../../shared/widgets/partner_ui.dart';
import '../../shared/widgets/saved_data_banner.dart';
import '../jobs/presentation/job_format.dart';
import '../registration/presentation/widgets/onboarding_scaffold.dart' show FieldLabel;
import 'enquiries_store.dart';

/// "Enquiries" tab inside My jobs: customer requests for a quote that match the partner's
/// skills / categories (any city, decided 30 Dec), and the partner's own quotes.
// Tap an enquiry → details → Send quote (one per enquiry) or Change my quote (while pending).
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

/// Bottom sheet with the whole enquiry, the partner's quote, and Send / Change quote.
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
                    ? 'No partner has sent a quote yet.'
                    : '${e.quoteCount} ${e.quoteCount == 1 ? 'partner has' : 'partners have'} sent a quote.',
                style: GoogleFonts.inter(fontSize: 13.5, height: 1.45, color: AppColors.textSecondary),
              ),
            if (quote == null && e.isOpen) ...[
              const SizedBox(height: AppSpacing.md),
              if (getIt<EnquiriesStore>().canQuote)
                PartnerButton(
                  label: 'Send quote',
                  orange: true,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    showQuoteForm(context, e);
                  },
                )
              else
                const _Notice('Go online to send a quote.'),
            ],
            if (e.canEditMyQuote) ...[
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Change my quote'),
                onPressed: () {
                  Navigator.pop(sheetContext);
                  showQuoteForm(context, e);
                },
              ),
              const SizedBox(height: 4),
              Text(
                'You can change it until the customer decides.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Form to send a quote, or to change the partner's quote while the customer hasn't decided.
Future<void> showQuoteForm(BuildContext context, Enquiry enquiry) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (_) => QuoteForm(enquiry: enquiry),
  );
}

/// Amount (whole rupees), days to finish and an optional message.
class QuoteForm extends StatefulWidget {
  const QuoteForm({super.key, required this.enquiry});

  final Enquiry enquiry;

  @override
  State<QuoteForm> createState() => _QuoteFormState();
}

class _QuoteFormState extends State<QuoteForm> {
  final EnquiriesStore _store = getIt<EnquiriesStore>();
  late final TextEditingController _amount;
  late final TextEditingController _message;
  late int _days;
  String? _error;

  bool get _editing => widget.enquiry.myQuote != null;

  @override
  void initState() {
    super.initState();
    final mine = widget.enquiry.myQuote;
    _amount = TextEditingController(text: mine != null ? '${mine.amount}' : '');
    _message = TextEditingController(text: mine?.message ?? '');
    _days = mine?.etaDays ?? 1;
  }

  @override
  void dispose() {
    _amount.dispose();
    _message.dispose();
    super.dispose();
  }

  int? get _amountValue => int.tryParse(_amount.text.trim());

  Future<void> _submit() async {
    final amount = _amountValue;
    if (amount == null || amount < 1) {
      setState(() => _error = 'Enter your price in rupees.');
      return;
    }
    if (amount > 10000000) {
      setState(() => _error = 'That amount looks too large. Please check it.');
      return;
    }
    final mine = widget.enquiry.myQuote;
    if (mine != null && mine.amount == amount && mine.etaDays == _days && (mine.message ?? '') == _message.text.trim()) {
      setState(() => _error = "You haven't changed anything yet.");
      return;
    }
    setState(() => _error = null);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final id = widget.enquiry.id;
    final error = _editing
        ? await _store.editQuote(id, amount: amount, etaDays: _days, message: _message.text)
        : await _store.sendQuote(id, amount: amount, etaDays: _days, message: _message.text);
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    navigator.pop();
    messenger.showSnackBar(SnackBar(
      content: Text(_editing ? 'Quote changed. The customer sees the new one.' : 'Quote sent. The customer will see it.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.enquiry;
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final amount = _amountValue;
        final sending = _store.busy;
        return Padding(
          // Keeps the form above the keyboard.
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _editing ? 'Change my quote' : 'Send quote',
                    style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w600, color: AppColors.primary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [e.code, e.title].join(' · '),
                    style: GoogleFonts.inter(fontSize: 13.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpacing.lg - 4),
                  const FieldLabel('Your price (₹)'),
                  TextField(
                    key: const ValueKey('quote-amount'),
                    controller: _amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
                    decoration: const InputDecoration(prefixText: '₹ ', hintText: 'e.g. 14000'),
                    onChanged: (_) => setState(() => _error = null),
                  ),
                  const SizedBox(height: AppSpacing.lg - 4),
                  const FieldLabel('Days to finish the work'),
                  PartnerCard(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Fewer days',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: _days > 1 ? () => setState(() => _days--) : null,
                        ),
                        Expanded(
                          child: Text(
                            _days == 1 ? '1 day' : '$_days days',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                          ),
                        ),
                        IconButton(
                          tooltip: 'More days',
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: _days < 365 ? () => setState(() => _days++) : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg - 4),
                  const FieldLabel('Message to the customer', optional: true),
                  TextField(
                    controller: _message,
                    maxLines: 3,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(hintText: 'e.g. Includes 4 cameras, DVR and 1 year service'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(_error!, style: GoogleFonts.inter(fontSize: 14, color: AppColors.error)),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  PartnerButton(
                    label: sending
                        ? 'Sending…'
                        : (_editing ? 'Save my quote' : 'Send quote')
                            + (amount != null && amount > 0 ? ' of ${formatRupees(amount)}' : ''),
                    orange: true,
                    onPressed: sending ? null : _submit,
                  ),
                  if (!_editing) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'You can send one quote for this enquiry. You can change it until the customer decides.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
