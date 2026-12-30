import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/di.dart';
import '../../../shared/contact_links.dart';
import '../../../shared/refresh.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../../documents/document_upload.dart';
import '../../my_profile/my_profile_store.dart';
import '../../registration/data/registration_demo_data.dart';
import '../../registration/domain/registration_draft.dart';
import '../../registration/presentation/widgets/onboarding_scaffold.dart';

/// Registration step 2 of 4 (mock page 3): KYC documents and bank account.
class KycScreen extends StatelessWidget {
  const KycScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Opened from Profile with the real record loaded: show the real documents (read only).
    final me = getIt<MyProfileStore>().profile;
    if (isEditingFromProfile(context) && me != null) return const _MyDocumentsView();

    final draft = getIt<RegistrationDraft>();
    return ListenableBuilder(
      listenable: draft,
      builder: (context, _) {
        final allRequiredDone = demoKycDocumentTypes
            .where((doc) => doc.isRequired)
            .every((doc) => draft.kycStatus(doc.id) != KycItemStatus.missing);
        return OnboardingScaffold(
          step: 2,
          title: 'Verify your identity',
          subtitle: 'Step 2 of 4 · KYC documents',
          editTitle: 'Documents and bank account',
          buttonLabel: 'Next: Skills and area',
          onContinue: allRequiredDone ? () => context.push('/skills-area') : null,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.primaryTint,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd + 2),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.shield_outlined, color: AppColors.secondary),
                  const SizedBox(width: AppSpacing.sm + 4),
                  Expanded(
                    child: Text(
                      'Our team checks your documents before you start receiving jobs. '
                      'Customers only see verified partners.',
                      style: GoogleFonts.inter(fontSize: 14, height: 1.45, color: AppColors.secondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md + 4),
            PartnerCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (index, doc) in demoKycDocumentTypes.indexed) ...[
                    if (index > 0) const Divider(height: 1),
                    _KycRow(doc: doc, draft: draft),
                  ],
                ],
              ),
            ),
            if (!allRequiredDone) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Add all required documents to continue.',
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// The partner's real documents and their review status, with **Add photo / Replace** and
/// **Add a document**. Files go to our server; the document's fileUrl gets the full link and
/// it waits for the CoreCraft team's check again ("Changed documents need approval again").
// TODO(bank): the database has no payout bank/UPI field yet (guide section 7).
class _MyDocumentsView extends StatefulWidget {
  const _MyDocumentsView();

  @override
  State<_MyDocumentsView> createState() => _MyDocumentsViewState();
}

class _MyDocumentsViewState extends State<_MyDocumentsView> {
  final MyProfileStore _store = getIt<MyProfileStore>();
  late final DocumentsApi _api = DocumentsApi(getIt<Dio>());

  /// The document whose photo is being sent, and how far (0.0 … 1.0).
  String? _uploadingType;
  double _progress = 0;
  bool _adding = false;

  bool get _busy => _uploadingType != null || _adding;

  Future<void> _upload(ProfileDocument doc) async {
    final messenger = ScaffoldMessenger.of(context);
    if (doc.status == DocumentStatus.approved) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Replace ${doc.title}?'),
          content: const Text(
            'This document is verified. A new photo will be checked again by the CoreCraft team before it counts.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Replace')),
          ],
        ),
      );
      if (replace != true || !mounted) return;
    }
    final file = await pickDocumentPhoto(context, title: doc.hasFile ? 'New photo: ${doc.title}' : 'Photo: ${doc.title}');
    if (file == null || !mounted) return;
    setState(() {
      _uploadingType = doc.type;
      _progress = 0;
    });
    final error = await _api.uploadFile(doc.type, file, onProgress: (p) {
      if (mounted) setState(() => _progress = p);
    });
    if (error == null) await _store.load(force: true);
    if (!mounted) return;
    setState(() => _uploadingType = null);
    messenger.showSnackBar(SnackBar(content: Text(error ?? '${doc.title} sent. Our team will check it.')));
  }

  Future<void> _addDocument(Set<String> usedTypes) async {
    final messenger = ScaffoldMessenger.of(context);
    final free = {for (final e in kDocumentTypes.entries) if (!usedTypes.contains(e.key)) e.key: e.value};
    final picked = await showModalBottomSheet<(String, String)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddDocumentSheet(types: free),
    );
    if (picked == null || !mounted) return;
    setState(() => _adding = true);
    final error = await _api.add(picked.$1, picked.$2);
    if (error == null) await _store.load(force: true);
    if (!mounted) return;
    setState(() => _adding = false);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    // Straight on to its photo (one flow, fewer taps).
    for (final doc in _store.profile?.documents ?? const <ProfileDocument>[]) {
      if (doc.type == picked.$1) return _upload(doc);
    }
  }

  Future<void> _view(ProfileDocument doc) async {
    final link = Uri.tryParse(doc.fileUrl ?? '');
    if (link == null) return;
    if (doc.isPdf) {
      final messenger = ScaffoldMessenger.of(context);
      if (!await ContactLinks.open(link)) {
        messenger.showSnackBar(const SnackBar(content: Text('Could not open the file on this phone')));
      }
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(doc.title, style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
              trailing: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(dialogContext),
              ),
            ),
            Flexible(
              child: InteractiveViewer(
                child: Image.network(
                  link.toString(),
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : const Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()),
                  errorBuilder: (context, _, __) => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('Could not load the photo. Check your internet and try again.'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final documents = _store.profile?.documents ?? const <ProfileDocument>[];
        final usedTypes = documents.map((d) => d.type).toSet();
        final canAdd = kDocumentTypes.keys.any((t) => !usedTypes.contains(t));
        return Scaffold(
          body: Column(
            children: [
              StepHeader(
                title: 'My documents',
                onBack: context.canPop() ? () => context.pop() : null,
              ),
              Expanded(
                // Pull down to see the CoreCraft team's latest check (approved / reason).
                child: RefreshIndicator(
                  onRefresh: () => refreshOrTell(context, () => _store.load(force: true), gotFresh: () => _store.isFresh),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.primaryTint,
                          borderRadius: BorderRadius.circular(AppSpacing.radiusMd + 2),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.shield_outlined, color: AppColors.secondary),
                            const SizedBox(width: AppSpacing.sm + 4),
                            Expanded(
                              child: Text(
                                'Add a clear photo of each document. Our team checks them before they count. '
                                'New or changed documents are checked again.',
                                style: GoogleFonts.inter(fontSize: 14, height: 1.45, color: AppColors.secondary),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md + 4),
                      if (documents.isEmpty)
                        const EmptyView(
                          icon: Icons.folder_open_outlined,
                          title: 'No documents yet',
                          message: 'Add your ID documents so the CoreCraft team can verify you.',
                        )
                      else
                        PartnerCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (final (index, doc) in documents.indexed) ...[
                                if (index > 0) const Divider(height: 1),
                                _DocumentRow(
                                  doc: doc,
                                  uploading: _uploadingType == doc.type,
                                  progress: _progress,
                                  onUpload: _busy ? null : () => _upload(doc),
                                  onView: doc.hasFile ? () => _view(doc) : null,
                                ),
                              ],
                            ],
                          ),
                        ),
                      if (canAdd) ...[
                        const SizedBox(height: AppSpacing.md),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _addDocument(usedTypes),
                          icon: _adding
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.add),
                          label: const Text('Add a document'),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'JPG or PNG photos, up to 5 MB each.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DocumentRow extends StatelessWidget {
  const _DocumentRow({
    required this.doc,
    required this.uploading,
    required this.progress,
    required this.onUpload,
    required this.onView,
  });

  final ProfileDocument doc;
  final bool uploading;
  final double progress;

  /// Null while another upload is running.
  final VoidCallback? onUpload;

  /// Null when there is no photo yet.
  final VoidCallback? onView;

  @override
  Widget build(BuildContext context) {
    const amber = Color(0xFFB45309);
    final (String label, Color color, Color tint, IconData icon) = switch (doc.status) {
      DocumentStatus.approved => ('Verified', AppColors.success, AppColors.successTint, Icons.check_circle_outline),
      DocumentStatus.rejected => ('Not accepted', AppColors.error, AppColors.error.withValues(alpha: 0.1), Icons.error_outline),
      DocumentStatus.pending => ('Under verification', amber, AppColors.warningTint, Icons.hourglass_top_rounded),
    };
    final Widget trailing;
    if (uploading) {
      trailing = SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(value: progress > 0 ? progress : null),
            const SizedBox(height: 4),
            Text('Sending ${(progress * 100).round()}%', style: GoogleFonts.inter(fontSize: 11.5, color: AppColors.textSecondary)),
          ],
        ),
      );
    } else {
      trailing = TextButton(
        onPressed: onUpload,
        child: Text(doc.hasFile ? 'Replace' : 'Add photo'),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.title,
                  style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  [if (doc.number != null && doc.number!.isNotEmpty) doc.number!, label].join(' · '),
                  style: GoogleFonts.inter(fontSize: 13.5, color: color),
                ),
                if (doc.shownRejectReason != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    ),
                    child: Text(
                      'Reason: ${doc.shownRejectReason}. Add a new photo to send it again.',
                      style: GoogleFonts.inter(fontSize: 13, color: AppColors.error, height: 1.35),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                const SizedBox(height: 2),
                if (onView != null)
                  InkWell(
                    onTap: onView,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(doc.isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined, size: 16, color: AppColors.secondary),
                        const SizedBox(width: 4),
                        Text(
                          doc.isPdf ? 'File added · View' : 'Photo added · View',
                          style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.secondary),
                        ),
                      ],
                    ),
                  )
                else
                  Text('No photo yet', style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
              ],
            ),
          ),
          trailing,
        ],
      ),
    );
  }
}

/// Pick a document type and type its number.
class _AddDocumentSheet extends StatefulWidget {
  const _AddDocumentSheet({required this.types});

  /// docType → label, only the types the partner doesn't have yet.
  final Map<String, String> types;

  @override
  State<_AddDocumentSheet> createState() => _AddDocumentSheetState();
}

class _AddDocumentSheetState extends State<_AddDocumentSheet> {
  late String _type = widget.types.keys.first;
  final _number = TextEditingController();

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _number.text.trim().length >= 3;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Add a document',
            style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.md),
          DropdownButtonFormField<String>(
            initialValue: _type,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Document'),
            items: [
              for (final e in widget.types.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _type = v ?? _type),
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          TextField(
            controller: _number,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [LengthLimitingTextInputFormatter(40)],
            decoration: const InputDecoration(labelText: 'Document number', hintText: 'As it is on the card'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.lg),
          PartnerButton(
            label: 'Next: add its photo',
            onPressed: valid ? () => Navigator.pop(context, (_type, _number.text.trim())) : null,
          ),
        ],
      ),
    );
  }
}

class _KycRow extends StatelessWidget {
  const _KycRow({required this.doc, required this.draft});

  final KycDocumentType doc;
  final RegistrationDraft draft;

  IconData get _icon => switch (doc.id) {
        'photo' => Icons.person_outline,
        'aadhaar' => Icons.badge_outlined,
        'pan' => Icons.credit_card_outlined,
        'skill-certificate' => Icons.workspace_premium_outlined,
        _ => Icons.account_balance_outlined,
      };

  Future<void> _upload(BuildContext context) async {
    // TODO(phase-1): pick a real file (image_picker / file_picker) and send it to POST /professional/kyc.
    final picked = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Upload ${doc.title}',
                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primary),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(sheetContext, true),
            ),
            ListTile(
              leading: const Icon(Icons.upload_file_outlined),
              title: const Text('Choose a file'),
              onTap: () => Navigator.pop(sheetContext, true),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
    if (picked != true || !context.mounted) return;
    draft.update(() => draft.kyc[doc.id] = KycItemStatus.underVerification);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${doc.title} uploaded — our team will check it.')),
    );
  }

  Future<void> _addBank(BuildContext context) async {
    final account = await showModalBottomSheet<BankAccount>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _BankAccountSheet(initial: draft.bankAccount),
    );
    if (account != null) draft.update(() => draft.bankAccount = account);
  }

  void _showUnderReview(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(doc.title),
        content: const Text(
          'Our team is checking this document. You will get a notification when it is verified.',
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = draft.kycStatus(doc.id);
    final isBank = doc.kind == KycDocumentKind.bankAccount;

    final (Color tint, Color iconColor) = switch (status) {
      KycItemStatus.verified => (AppColors.successTint, AppColors.success),
      KycItemStatus.underVerification => (AppColors.warningTint, const Color(0xFFB45309)),
      KycItemStatus.missing => (AppColors.primaryTint, AppColors.secondary),
    };
    final (String subtitle, Color subtitleColor) = switch (status) {
      KycItemStatus.verified => ('Uploaded', AppColors.success),
      KycItemStatus.underVerification => (
          isBank ? '${draft.bankAccount!.masked} · Under verification' : 'Under verification',
          const Color(0xFFB45309),
        ),
      KycItemStatus.missing => (doc.hint, AppColors.textSecondary),
    };

    final Widget trailing = switch (status) {
      KycItemStatus.verified => const Icon(Icons.check, color: AppColors.success, size: 28),
      KycItemStatus.underVerification => TextButton(
          onPressed: () => isBank ? _addBank(context) : _showUnderReview(context),
          child: Text(
            isBank ? 'Edit' : 'View',
            style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.secondary),
          ),
        ),
      KycItemStatus.missing => OutlinedButton(
          onPressed: () => isBank ? _addBank(context) : _upload(context),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            foregroundColor: AppColors.secondary,
            side: const BorderSide(color: AppColors.secondary),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
            textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          child: Text(isBank ? 'Add' : 'Upload'),
        ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
            child: Icon(_icon, color: iconColor),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.title,
                  style: GoogleFonts.inter(fontSize: 15.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: GoogleFonts.inter(fontSize: 13.5, color: subtitleColor)),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          trailing,
        ],
      ),
    );
  }
}

/// Bottom sheet form for the payout bank account.
class _BankAccountSheet extends StatefulWidget {
  const _BankAccountSheet({this.initial});

  final BankAccount? initial;

  @override
  State<_BankAccountSheet> createState() => _BankAccountSheetState();
}

class _BankAccountSheetState extends State<_BankAccountSheet> {
  late final _holder = TextEditingController(text: widget.initial?.holderName);
  late final _number = TextEditingController(text: widget.initial?.accountNumber);
  late final _confirm = TextEditingController(text: widget.initial?.accountNumber);
  late final _ifsc = TextEditingController(text: widget.initial?.ifsc);

  // IFSC: 4 letters, a 0, then 6 letters or digits (e.g. SBIN0001234).
  static final _ifscPattern = RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$');

  @override
  void dispose() {
    for (final c in [_holder, _number, _confirm, _ifsc]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _error {
    if (_holder.text.trim().length < 2) return null; // not filled yet — no message
    if (_number.text.length < 9) return null;
    if (_confirm.text != _number.text) return 'Account numbers do not match';
    if (_ifsc.text.length == 11 && !_ifscPattern.hasMatch(_ifsc.text)) return 'IFSC looks wrong (e.g. SBIN0001234)';
    return null;
  }

  bool get _isValid =>
      _holder.text.trim().length >= 2 &&
      _number.text.length >= 9 &&
      _confirm.text == _number.text &&
      _ifscPattern.hasMatch(_ifsc.text);

  @override
  Widget build(BuildContext context) {
    void redraw(String _) => setState(() {});
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Bank account for payouts',
            style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _holder,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Account holder name'),
            onChanged: redraw,
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          TextField(
            controller: _number,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(18)],
            decoration: const InputDecoration(labelText: 'Account number'),
            onChanged: redraw,
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          TextField(
            controller: _confirm,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(18)],
            decoration: const InputDecoration(labelText: 'Re-enter account number'),
            onChanged: redraw,
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          TextField(
            controller: _ifsc,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
              LengthLimitingTextInputFormatter(11),
              TextInputFormatter.withFunction((_, value) => value.copyWith(text: value.text.toUpperCase())),
            ],
            decoration: InputDecoration(labelText: 'IFSC code', errorText: _error),
            onChanged: redraw,
          ),
          const SizedBox(height: AppSpacing.lg),
          PartnerButton(
            label: 'Save bank account',
            onPressed: _isValid
                ? () => Navigator.pop(
                      context,
                      BankAccount(holderName: _holder.text.trim(), accountNumber: _number.text, ifsc: _ifsc.text),
                    )
                : null,
          ),
        ],
      ),
    );
  }
}
