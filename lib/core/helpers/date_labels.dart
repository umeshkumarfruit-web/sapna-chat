/// Small date formatters, kept dependency-free.
abstract final class DateLabels {
  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const List<String> _days = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
    'Friday', 'Saturday', 'Sunday',
  ];

  static int _daysAgo(DateTime d, DateTime now) => DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(d.year, d.month, d.day)).inDays;

  /// 9:05 AM
  static String time(DateTime d) {
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final minute = d.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  /// Today, Yesterday, a weekday, or 4 Mar 2026.
  static String day(DateTime d, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final ago = _daysAgo(d, today);
    if (ago == 0) return 'Today';
    if (ago == 1) return 'Yesterday';
    if (ago > 1 && ago < 7) return _days[d.weekday - 1];
    final year = d.year == today.year ? '' : ' ${d.year}';
    return '${d.day} ${_months[d.month - 1]}$year';
  }

  /// Compact stamp for chat rows: the time today, otherwise the day.
  static String stamp(DateTime d, {DateTime? now}) {
    final label = day(d, now: now);
    return label == 'Today' ? time(d) : label;
  }

  static String ago(DateTime d, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(d);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    return day(d, now: now);
  }

  static String lastSeen(DateTime? d, {DateTime? now}) {
    if (d == null) return 'Offline';
    final label = day(d, now: now);
    final prefix = switch (label) {
      'Today' => 'today',
      'Yesterday' => 'yesterday',
      _ => label,
    };
    return 'Last seen $prefix at ${time(d)}';
  }

  /// 0:42 or 12:05
  static String duration(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}
