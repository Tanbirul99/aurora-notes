import 'package:intl/intl.dart';

/// Human-friendly dates: "7:30 AM", "Yesterday", "Tomorrow, 8:00 AM".
abstract final class FriendlyTime {
  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String time(DateTime d) => DateFormat.jm().format(d);

  static String _day(DateTime d, DateTime now) {
    if (_sameDay(d, now)) return 'Today';
    if (_sameDay(d, now.add(const Duration(days: 1)))) return 'Tomorrow';
    if (_sameDay(d, now.subtract(const Duration(days: 1)))) return 'Yesterday';
    final days = d.difference(now).inDays.abs();
    if (days < 6) return DateFormat.EEEE().format(d);
    if (d.year == now.year) return DateFormat('EEE, MMM d').format(d);
    return DateFormat('MMM d, y').format(d);
  }

  /// Short stamp for a note card.
  static String card(DateTime d, {DateTime? now}) {
    final n = now ?? DateTime.now();
    if (_sameDay(d, n)) return time(d);
    if (_sameDay(d, n.subtract(const Duration(days: 1)))) return 'Yesterday';
    if (n.difference(d).inDays < 6) return DateFormat.E().format(d);
    if (d.year == n.year) return DateFormat.MMMd().format(d);
    return DateFormat.yMMMd().format(d);
  }

  /// "Edited 7:30 AM" / "Edited yesterday" / "Edited Dec 12".
  static String edited(DateTime d) {
    final n = DateTime.now();
    if (n.difference(d).inSeconds < 45) return 'Edited just now';
    if (_sameDay(d, n)) return 'Edited ${time(d)}';
    if (_sameDay(d, n.subtract(const Duration(days: 1)))) return 'Edited yesterday';
    return 'Edited ${d.year == n.year ? DateFormat.MMMd().format(d) : DateFormat.yMMMd().format(d)}';
  }

  /// "Tomorrow, 8:00 AM".
  static String reminder(DateTime d) => '${_day(d, DateTime.now())}, ${time(d)}';
}
