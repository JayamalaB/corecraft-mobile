import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/di.dart';
import '../../shared/contact_links.dart';
import '../../shared/widgets/partner_ui.dart';
import '../app_status/app_status.dart';

/// "Need help?" bottom sheet: Call or WhatsApp CoreCraft support in one tap (TL team's
/// UI/UX guide), with the numbers and hours the CoreCraft team set in the admin panel.
Future<void> showHelpSheet(BuildContext context) {
  final info = getIt<SupportInfo>();
  info.ensureLoaded();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (sheetContext) => ListenableBuilder(
      listenable: info,
      builder: (context, _) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: _HelpContent(contact: info.contact, loading: info.loading),
        ),
      ),
    ),
  );
}

class _HelpContent extends StatelessWidget {
  const _HelpContent({required this.contact, required this.loading});

  final SupportContact? contact;
  final bool loading;

  Future<void> _open(BuildContext context, Uri link, String failText) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final opened = await ContactLinks.open(link);
    if (opened) {
      navigator.pop();
    } else {
      messenger.showSnackBar(SnackBar(content: Text(failText)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = contact;
    final call = c?.phone == null ? null : ContactLinks.call(c!.phone!);
    final whatsapp = c?.whatsapp == null ? null : ContactLinks.whatsapp(c!.whatsapp!);
    final email = c?.email == null ? null : ContactLinks.email(c!.email!);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Need help?', style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w600, color: AppColors.primary)),
        const SizedBox(height: 4),
        Text(
          c?.hours != null ? 'CoreCraft support · ${c!.hours}' : 'Talk to the CoreCraft team.',
          style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        if (c == null && loading)
          const Padding(padding: EdgeInsets.all(AppSpacing.md), child: Center(child: CircularProgressIndicator()))
        else if (c == null || c.isEmpty)
          Text(
            c == null
                ? "Couldn't load the support contact. Check your internet and try again."
                : 'The support contact has not been set yet.',
            style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
          )
        else ...[
          if (call != null)
            PartnerButton(
              label: 'Call ${c.phone}',
              onPressed: () => _open(context, call, 'Could not open the dialer'),
            ),
          if (whatsapp != null) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: () => _open(context, whatsapp, 'Could not open WhatsApp'),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('Chat on WhatsApp'),
            ),
          ],
          if (email != null) ...[
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: () => _open(context, email, 'Could not open email'),
              child: Text('Email ${c.email}'),
            ),
          ],
        ],
      ],
    );
  }
}

/// Small "Contact support" link for screens like "under review" or maintenance.
class ContactSupportButton extends StatelessWidget {
  const ContactSupportButton({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => showHelpSheet(context),
      icon: Icon(Icons.support_agent, color: color ?? AppColors.secondary),
      label: Text(
        'Contact support',
        style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600, color: color ?? AppColors.secondary),
      ),
    );
  }
}
