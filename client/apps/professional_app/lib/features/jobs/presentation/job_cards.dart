import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../shared/contact_links.dart';
import '../../../shared/widgets/partner_ui.dart';
import '../domain/job.dart';
import 'job_format.dart';

/// Address with the city added when the address doesn't already name it.
String jobPlace(Job job) => job.city.isEmpty || job.address.toLowerCase().contains(job.city.toLowerCase())
    ? job.address
    : '${job.address}, ${job.city}';

/// Opens the dialer or Google Maps; shows a short message when that is not possible.
Future<void> openJobLink(BuildContext context, Uri? link, String missing) async {
  final messenger = ScaffoldMessenger.of(context);
  if (link == null || !await ContactLinks.open(link)) {
    messenger.showSnackBar(SnackBar(content: Text(link == null ? missing : 'Could not open it on this phone')));
  }
}

void callCustomer(BuildContext context, Job job) =>
    openJobLink(context, ContactLinks.call(job.customerPhone), 'No phone number on this booking');

void openMap(BuildContext context, Job job) =>
    openJobLink(context, ContactLinks.directions(jobPlace(job)), 'No address on this booking');

/// Navy card for the job to do now, with one-tap Call and Map (Home and Jobs → In progress).
class NextJobCard extends StatelessWidget {
  const NextJobCard({super.key, required this.job, required this.onOpen});

  final Job job;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final working = job.status.isOngoing;
    Widget button(IconData icon, String label, VoidCallback onTap, {bool filled = false}) => Expanded(
          child: SizedBox(
            height: 46,
            child: filled
                ? FilledButton.icon(
                    onPressed: onTap,
                    icon: Icon(icon, size: 20),
                    label: Text(label),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.primary,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
                      textStyle: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w600),
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: onTap,
                    icon: Icon(icon, size: 20),
                    label: Text(label),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
                      textStyle: GoogleFonts.inter(fontSize: 14.5, fontWeight: FontWeight.w600),
                    ),
                  ),
          ),
        );
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md + 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (working)
                    const PillTag(label: 'In progress', background: AppColors.successTint, foreground: Color(0xFF15803D))
                  else
                    const PillTag(label: 'Next job'),
                  const Spacer(),
                  Text(
                    '${JobFormat.relativeDay(job.start)} · ${JobFormat.time(job.start)}',
                    style: GoogleFonts.inter(fontSize: 14, color: Colors.white.withValues(alpha: 0.9)),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                job.title,
                style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white),
              ),
              const SizedBox(height: 2),
              Text(
                '#${job.id} · ${job.customerName}',
                style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withValues(alpha: 0.85)),
              ),
              const SizedBox(height: 2),
              Text(
                jobPlace(job),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(fontSize: 13, color: Colors.white.withValues(alpha: 0.85)),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  button(Icons.call_outlined, 'Call', () => callCustomer(context, job)),
                  const SizedBox(width: AppSpacing.sm),
                  button(Icons.navigation_outlined, 'Map', () => openMap(context, job)),
                  const SizedBox(width: AppSpacing.sm),
                  button(Icons.arrow_forward, 'Open', onOpen, filled: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
