import 'entities/tt_report_models.dart';

const int kReportsMaxRangeDays = 3650;

String ttIsoDate(DateTime d) {
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

DateTime? ttParseIsoDate(String raw) {
  final s = raw.trim();
  if (s.length < 10) return null;
  final part = s.substring(0, 10);
  final pieces = part.split('-');
  if (pieces.length != 3) return null;
  final y = int.tryParse(pieces[0]);
  final m = int.tryParse(pieces[1]);
  final d = int.tryParse(pieces[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

({String dateFrom, String dateTo}) ttPeriodToDates(
  DateTime anchor,
  TtPeriodGranularity granularity,
) {
  switch (granularity) {
    case TtPeriodGranularity.week:
      final start = DateTime(
        anchor.year,
        anchor.month,
        anchor.day,
      ).subtract(Duration(days: anchor.weekday - DateTime.monday));
      final end = start.add(const Duration(days: 6));
      return (dateFrom: ttIsoDate(start), dateTo: ttIsoDate(end));
    case TtPeriodGranularity.month:
      final start = DateTime(anchor.year, anchor.month, 1);
      final end = DateTime(anchor.year, anchor.month + 1, 0);
      return (dateFrom: ttIsoDate(start), dateTo: ttIsoDate(end));
    case TtPeriodGranularity.quarter:
      final q = (anchor.month - 1) ~/ 3;
      final start = DateTime(anchor.year, q * 3 + 1, 1);
      final end = DateTime(anchor.year, q * 3 + 4, 0);
      return (dateFrom: ttIsoDate(start), dateTo: ttIsoDate(end));
    case TtPeriodGranularity.year:
      return (
        dateFrom: ttIsoDate(DateTime(anchor.year, 1, 1)),
        dateTo: ttIsoDate(DateTime(anchor.year, 12, 31)),
      );
    case TtPeriodGranularity.all:
      final to = DateTime(anchor.year, anchor.month, anchor.day);
      final from = to.subtract(const Duration(days: kReportsMaxRangeDays));
      final floor = DateTime(2000, 1, 1);
      return (
        dateFrom: ttIsoDate(from.isBefore(floor) ? floor : from),
        dateTo: ttIsoDate(to),
      );
  }
}

DateTime ttShiftPeriod(
  DateTime anchor,
  TtPeriodGranularity granularity,
  int delta,
) {
  return switch (granularity) {
    TtPeriodGranularity.week => anchor.add(Duration(days: 7 * delta)),
    TtPeriodGranularity.month => DateTime(anchor.year, anchor.month + delta, 1),
    TtPeriodGranularity.quarter => DateTime(
      anchor.year,
      anchor.month + 3 * delta,
      1,
    ),
    TtPeriodGranularity.year => DateTime(anchor.year + delta, 1, 1),
    TtPeriodGranularity.all => anchor,
  };
}

const _shortMonths = [
  'янв',
  'фев',
  'мар',
  'апр',
  'май',
  'июн',
  'июл',
  'авг',
  'сен',
  'окт',
  'ноя',
  'дек',
];

const _fullMonths = [
  'Январь',
  'Февраль',
  'Март',
  'Апрель',
  'Май',
  'Июнь',
  'Июль',
  'Август',
  'Сентябрь',
  'Октябрь',
  'Ноябрь',
  'Декабрь',
];

String ttMonthName(int month) => _fullMonths[month - 1];

String ttFormatShortIso(String iso, {bool withYear = false}) {
  final d = ttParseIsoDate(iso);
  if (d == null) return iso;
  final base = '${d.day} ${_shortMonths[d.month - 1]}';
  return withYear ? '$base ${d.year}' : base;
}

String ttFormatPeriodTitle({
  required DateTime anchor,
  required TtPeriodGranularity granularity,
  required String dateFrom,
  required String dateTo,
  required bool customRange,
}) {
  if (customRange) {
    return '${ttFormatShortIso(dateFrom, withYear: true)} — ${ttFormatShortIso(dateTo, withYear: true)}';
  }
  return switch (granularity) {
    TtPeriodGranularity.all => 'За всё время',
    TtPeriodGranularity.month =>
      '${_fullMonths[anchor.month - 1]} ${anchor.year}',
    TtPeriodGranularity.quarter =>
      '${(anchor.month - 1) ~/ 3 + 1} кв. ${anchor.year}',
    TtPeriodGranularity.year => '${anchor.year} год',
    TtPeriodGranularity.week =>
      '${ttFormatShortIso(dateFrom)} — ${ttFormatShortIso(dateTo, withYear: true)}',
  };
}

String ttFormatHours(double hours) {
  final rounded = hours.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return '${rounded.replaceFirst('.', ',')} ч';
}

String ttFormatMoney(double value, String currency) {
  final neg = value < 0;
  final abs = value.abs();
  final whole = abs.truncateToDouble() == abs;
  final raw = whole ? abs.toStringAsFixed(0) : abs.toStringAsFixed(2);
  final parts = raw.split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]}\u00A0',
  );
  final body = parts.length == 1
      ? intPart
      : '$intPart,${parts[1].replaceFirst(RegExp(r'0+$'), '')}';
  final cur = currency.trim().toUpperCase();
  final sign = neg ? '−' : '';
  return cur.isEmpty ? '$sign$body' : '$sign$body\u00A0$cur';
}
