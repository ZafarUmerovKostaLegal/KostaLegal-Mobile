abstract final class WeeklyReportingLock {
  static const submitHour = 12;

  static String saturdayStartOfReportingWeek(String ymd) {
    final d = _parseYmd(ymd);
    if (d == null) return ymd;
    final t = DateTime.utc(d.year, d.month, d.day, 12);
    final back = (t.weekday - DateTime.saturday + 7) % 7;
    final sat = t.subtract(Duration(days: back));
    return _fmtYmd(sat);
  }

  static String ymdAddCalendarDays(String ymd, int days) {
    final d = _parseYmd(ymd);
    if (d == null) return ymd;
    final t = DateTime.utc(
      d.year,
      d.month,
      d.day,
      12,
    ).add(Duration(days: days));
    return _fmtYmd(t);
  }

  static int daysFromSaturdayToSubmit({int dow = 1}) => ((dow - 6 + 7) % 7) + 7;

  static DateTime reportingWeekCloseInstantUtc(String workDateYmd) {
    final sat = saturdayStartOfReportingWeek(workDateYmd);
    final closeYmd = ymdAddCalendarDays(sat, daysFromSaturdayToSubmit());
    final date = _parseYmd(closeYmd);
    if (date == null) throw FormatException('Invalid work date', workDateYmd);
    return DateTime.utc(date.year, date.month, date.day, submitHour - 5);
  }

  static bool isWorkDateInClosedReportingPeriod(
    String workDateYmd, [
    DateTime? now,
  ]) {
    final ymd = workDateYmd.trim();
    if (_parseYmd(ymd) == null) return false;
    final n = now ?? DateTime.now().toUtc();
    return !n.isBefore(reportingWeekCloseInstantUtc(ymd));
  }

  static String latestClosedDay([DateTime? now]) {
    final today = localTodayYmdInSubmitTz(now);
    final friday = ymdAddCalendarDays(saturdayStartOfReportingWeek(today), -1);
    return isWorkDateInClosedReportingPeriod(friday, now)
        ? friday
        : ymdAddCalendarDays(friday, -7);
  }

  static String localTodayYmdInSubmitTz([DateTime? now]) {
    final local = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 5));
    return _fmtYmd(local);
  }

  static bool isWorkDateInCurrentReportingWeek(
    String workDateYmd, [
    DateTime? now,
  ]) {
    final wd = workDateYmd.trim();
    if (_parseYmd(wd) == null) return false;
    final today = localTodayYmdInSubmitTz(now);
    return saturdayStartOfReportingWeek(wd) ==
        saturdayStartOfReportingWeek(today);
  }

  static ({String weekStart, String weekEnd}) reportingWeekBounds(
    String workDateYmd,
  ) {
    final weekStart = saturdayStartOfReportingWeek(workDateYmd);
    return (weekStart: weekStart, weekEnd: ymdAddCalendarDays(weekStart, 6));
  }

  static final _ymdRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static DateTime? _parseYmd(String ymd) {
    final s = ymd.trim();
    if (!_ymdRe.hasMatch(s)) return null;
    final p = s.split('-').map(int.parse).toList();
    final date = DateTime.utc(p[0], p[1], p[2]);
    return _fmtYmd(date) == s ? date : null;
  }

  static String _fmtYmd(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }
}
