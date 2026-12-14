import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../utils/week_utils.dart';

/// Builds the data behind every weekly report.
///
/// Shape (same as the `deviations` collection, so existing screens keep
/// working unchanged):
///
///   { 'Week 50 (07 Dec 2026 to 13 Dec 2026)': {
///        'Rider Name': { 'Monday': {grossIncome, netIncome,
///                                    grossDeviation, netGrossDifference, ...} } } }
///
/// WHY THIS EXISTS
///   The weekly screens used to read *only* the `deviations` collection, which
///   is a secondary copy written after a clock-out/correction. If that second
///   write was skipped or landed under another week label, the day showed in
///   the daily report (which reads `users/{uid}.clockouts`) but was missing
///   from the weekly report. `users/{uid}.clockouts` is the source of truth,
///   and its key (`dd MMM yyyy`) is the *actual day worked* — also for
///   corrections — so weekly data is now derived from it and `deviations` is
///   used only to preserve the originally stored deviation figures.
class WeeklyDataService {
  WeeklyDataService._();

  static double _num(dynamic v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0.0);

  static Future<Map<String, Map<String, dynamic>>> loadWeeks({
    FirebaseFirestore? firestore,
  }) async {
    final fs = firestore ?? FirebaseFirestore.instance;

    // 1) What is already stored in `deviations`.
    final stored = <String, Map<String, dynamic>>{};
    final devSnap = await fs.collection('deviations').get();
    for (final doc in devSnap.docs) {
      stored[doc.id] = Map<String, dynamic>.from(doc.data());
    }

    // 2) What the riders actually clocked out (source of truth).
    final derived = <String, Map<String, Map<String, Map<String, dynamic>>>>{};
    try {
      final users = await fs.collection('users').where('userRank', isEqualTo: 'Rider').get();
      for (final u in users.docs) {
        final data = u.data();
        final name = (data['userName'] ?? u.id).toString();
        final target = _num(data['dailyTarget']);
        final clockouts = data['clockouts'];
        if (clockouts is! Map) continue;

        clockouts.forEach((rawKey, rawVal) {
          if (rawVal is! Map) return;
          final day = WeekUtils.parseDayKey(rawKey.toString());
          if (day == null) return;

          final gross = _num(rawVal['grossIncome']);
          final net = _num(rawVal['netIncome']);
          // Same retention the weekly screen already applies (4 months).
          if (day.isBefore(DateTime.now().subtract(const Duration(days: 120)))) return;
          final label = WeekUtils.weekLabel(day);
          final weekday = WeekUtils.weekdayName(day);

          derived
              .putIfAbsent(label, () => {})
              .putIfAbsent(name, () => {})[weekday] = {
            'grossIncome': gross,
            'netIncome': net,
            'grossDeviation': gross - target,
            'netGrossDifference': gross - net,
            'date': rawKey.toString(),
            'isCorrection': rawVal['isCorrection'] == true || rawVal['correctedAt'] != null,
          };
        });
      }
    } catch (e) {
      // Never break the weekly screen if the users query is unavailable;
      // fall back to whatever `deviations` holds.
      debugPrint('WeeklyDataService: could not read clockouts: $e');
    }

    // 3) Merge. For every (week, rider) that has real clock-outs, those win.
    //    If the stored deviation row for the same day carries the same gross
    //    figure we keep its stored numbers (they used the target of that
    //    time). Stored days with no matching clock-out are dropped for that
    //    rider/week — they were written under the wrong day.
    final result = <String, Map<String, dynamic>>{};
    for (final e in stored.entries) {
      result[e.key] = {
        for (final u in e.value.entries)
          u.key: u.value is Map ? Map<String, dynamic>.from(u.value as Map) : u.value,
      };
    }

    derived.forEach((label, riders) {
      final week = result.putIfAbsent(label, () => <String, dynamic>{});
      riders.forEach((name, days) {
        final storedDays = week[name] is Map ? Map<String, dynamic>.from(week[name] as Map) : <String, dynamic>{};
        final merged = <String, dynamic>{};
        days.forEach((weekday, d) {
          final s = storedDays[weekday];
          if (s is Map && (_num(s['grossIncome']) - _num(d['grossIncome'])).abs() < 0.01) {
            merged[weekday] = {
              ...Map<String, dynamic>.from(s),
              'date': d['date'],
              'isCorrection': d['isCorrection'],
            };
          } else {
            merged[weekday] = d;
          }
        });
        week[name] = merged;
      });
    });

    return result;
  }
}
