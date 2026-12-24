import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// "No internet · showing saved data from today, 10:42 AM" with Retry (TL team's UI/UX
/// guide: works on low networks — recent data is saved, with a retry option).
class SavedDataBanner extends StatelessWidget {
  const SavedDataBanner({super.key, required this.savedAt, required this.onRetry});

  final DateTime savedAt;
  final VoidCallback onRetry;

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// "today, 10:42 AM" or "12 Dec, 10:42 AM".
  static String when(DateTime t, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final clock = '$hour:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
    final sameDay = t.year == today.year && t.month == today.month && t.day == today.day;
    return sameDay ? 'today, $clock' : '${t.day} ${_months[t.month - 1]}, $clock';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(color: AppColors.warningTint, borderRadius: BorderRadius.circular(AppSpacing.radiusMd)),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 20, color: Color(0xFFB45309)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'No internet · showing saved data from ${when(savedAt)}',
              style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF8A4B00)),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
