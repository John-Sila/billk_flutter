import 'package:intl/intl.dart';

/// One single source of truth for week labels and day keys.
///
/// Previously `clock_out.dart`, `require.dart`, `this_week_as_is.dart` and
/// `wage_evaluator.dart` each had their own copy of the week-number maths
/// (and `require.dart`'s copy was a *different* formula). That could put the
/// same real-world week under two different `deviations/{label}` documents.
/// Everything now goes through here.
class WeekUtils {
  WeekUtils._();

  static final DateFormat _dayFmt = DateFormat('dd MMM yyyy', 'en_US');
  static final DateFormat _weekdayFmt = DateFormat('EEEE', 'en_US');

  /// ISO-8601 week number (weeks start on Monday, week 1 holds the first
  /// Thursday of the year). Matches the old clock-out formula everywhere it
  /// was valid, and also handles the year boundaries correctly.
  static int isoWeek(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    final thursday = d.add(Duration(days: 4 - d.weekday));
    final jan1 = DateTime(thursday.year, 1, 1);
    final dayOfYear = thursday.difference(jan1).inDays + 1;
    return ((dayOfYear - 1) ~/ 7) + 1;
  }

  static DateTime monday(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  /// `Week 50 (07 Dec 2026 to 13 Dec 2026)` — the id of a doc in `deviations`.
  static String weekLabel(DateTime date) {
    final mon = monday(date);
    final sun = mon.add(const Duration(days: 6));
    return 'Week ${isoWeek(date)} (${_dayFmt.format(mon)} to ${_dayFmt.format(sun)})';
  }

  /// `Monday`, `Tuesday`, ...
  static String weekdayName(DateTime date) => _weekdayFmt.format(date);

  /// `dd MMM yyyy` key used in `users/{uid}.clockouts` and requirements.
  static String dayKey(DateTime date) => _dayFmt.format(date);

  /// Parses a `dd MMM yyyy` key; null when it is not in that format.
  static DateTime? parseDayKey(String key) {
    try {
      return _dayFmt.parse(key.trim());
    } catch (_) {
      return null;
    }
  }
}
