import '../domain/job.dart';

/// Date and time text used by the job screens ("Mon, 14 Dec", "2:00 to 5:00 PM").
abstract final class JobFormat {
  static const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// "Mon, 14 Dec"
  static String day(DateTime d) => '${weekdays[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}';

  /// "14 Dec"
  static String shortDay(DateTime d) => '${d.day} ${months[d.month - 1]}';

  /// "2:00 PM"
  static String time(DateTime d) => '${clock(d)} ${period(d)}';

  /// "2:00 to 5:00 PM", or "11:00 AM to 1:00 PM" when the period changes.
  static String timeRange(DateTime from, DateTime? to) => to == null
      ? time(from)
      : period(from) == period(to) ? '${clock(from)} to ${time(to)}' : '${time(from)} to ${time(to)}';

  /// "Today", "Tomorrow" or "Fri, 11 Dec".
  static String relativeDay(DateTime d) {
    final now = DateTime.now();
    final days = DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;
    if (days == 0) return 'Today';
    if (days == 1) return 'Tomorrow';
    return day(d);
  }

  /// "#CC1042 · 4 cameras"
  static String caseLine(Job job) => job.detail == null ? '#${job.id}' : '#${job.id} · ${job.detail}';

  /// "09:42"
  static String countdown(Duration left) {
    if (left.isNegative) return '00:00';
    final minutes = left.inMinutes.toString().padLeft(2, '0');
    final seconds = (left.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// "2:00" (12-hour clock, no AM/PM).
  static String clock(DateTime d) {
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$hour:${d.minute.toString().padLeft(2, '0')}';
  }

  /// "AM" or "PM".
  static String period(DateTime d) => d.hour < 12 ? 'AM' : 'PM';

  /// "Morning", "Afternoon" or "Evening" (used on the Home job request card).
  static String partOfDay(DateTime d) => d.hour < 12 ? 'Morning' : (d.hour < 17 ? 'Afternoon' : 'Evening');

}
