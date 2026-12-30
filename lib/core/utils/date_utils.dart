import 'package:intl/intl.dart';

class AppDateUtils {
  const AppDateUtils._();

  static String todayUtcDateString([DateTime? now]) {
    final utc = (now ?? DateTime.now()).toUtc();
    return _yyyyMmDd(utc);
  }

  static String yesterdayUtcDateString([DateTime? now]) {
    final utc = (now ?? DateTime.now()).toUtc().subtract(
      const Duration(days: 1),
    );
    return _yyyyMmDd(utc);
  }

  static String _yyyyMmDd(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  /// Returns `DD/MM/YYYY` matching `formatDateDMY` in `check-in.tsx`.
  static String formatDmy(String isoDate) {
    final parts = isoDate.split('T').first.split('-');
    if (parts.length != 3) return isoDate;
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }

  static String formatLocalDateTime(DateTime? dt) {
    if (dt == null) return '—';
    return DateFormat('dd MMM yyyy, HH:mm').format(dt.toLocal());
  }

  static String formatLocalDate(DateTime? dt) {
    if (dt == null) return '—';
    return DateFormat('dd MMM yyyy').format(dt.toLocal());
  }

  static String timeAgo(DateTime dt, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 30) return '${diff.inDays}d ago';
    return formatLocalDate(dt);
  }

  /// Computes 7-day cycle state from `wallets.checkin_streak` and `last_checkin_date` (UTC).
  static ({bool claimedToday, int nextDay, int completedInCycle})
  checkinCycleState({
    required int streak,
    required String? lastCheckinDate,
    DateTime? now,
  }) {
    final today = todayUtcDateString(now);
    final yesterday = yesterdayUtcDateString(now);
    final claimedToday = lastCheckinDate == today;
    if (claimedToday) {
      final dayInCycle = streak <= 0 ? 1 : ((streak - 1) % 7) + 1;
      return (
        claimedToday: true,
        nextDay: dayInCycle,
        completedInCycle: dayInCycle,
      );
    }
    if (lastCheckinDate == yesterday && streak > 0) {
      final nextDay = (streak % 7) + 1;
      return (
        claimedToday: false,
        nextDay: nextDay,
        completedInCycle: nextDay - 1,
      );
    }
    return (claimedToday: false, nextDay: 1, completedInCycle: 0);
  }
}
