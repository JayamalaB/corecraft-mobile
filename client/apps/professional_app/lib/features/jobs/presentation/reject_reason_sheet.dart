import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../shared/widgets/partner_ui.dart';
import '../data/jobs_demo_data.dart';

/// Bottom sheet asking why a job offer is rejected. Returns the reason, or null if closed.
Future<String?> showRejectReasonSheet(BuildContext context) => showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => const _RejectReasonSheet(),
    );

class _RejectReasonSheet extends StatefulWidget {
  const _RejectReasonSheet();

  @override
  State<_RejectReasonSheet> createState() => _RejectReasonSheetState();
}

class _RejectReasonSheetState extends State<_RejectReasonSheet> {
  String? _reason;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md + 4, 0, AppSpacing.md + 4, AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Why are you rejecting?',
              style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.primary),
            ),
            const SizedBox(height: 2),
            Text(
              'This helps us send you better-matched jobs.',
              style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.sm),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (value) => setState(() => _reason = value),
              child: Column(
                children: [
                  for (final reason in demoRejectReasons)
                    RadioListTile<String>(
                      value: reason,
                      contentPadding: EdgeInsets.zero,
                      title: Text(reason, style: GoogleFonts.inter(fontSize: 15)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            PartnerButton(
              label: 'Reject job',
              onPressed: _reason == null ? null : () => Navigator.pop(context, _reason),
            ),
          ],
        ),
      ),
    );
  }
}
