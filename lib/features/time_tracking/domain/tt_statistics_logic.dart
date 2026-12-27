import 'dart:math';

import 'package:intl/intl.dart';

import 'entities/tt_projects.dart';
import 'entities/tt_statistics.dart';
import 'tt_projects_logic.dart';

bool _matches(String query, Iterable<String> fields) =>
    fields.join(' ').toLowerCase().contains(query.trim().toLowerCase());

List<StatsSubject> searchSubjects(List<StatsSubject> subjects, String query) =>
    [
      for (final subject in subjects)
        if (_matches(query, [subject.name, subject.note])) subject,
    ];

List<StatsRow> searchStatsRows(List<StatsRow> rows, String query) => [
  for (final row in rows)
    if (_matches(query, [
      row.person,
      row.project,
      row.client,
      row.task,
      row.team,
      row.partner,
      row.period,
    ]))
      row,
];

const _maxDays = 31;

DateTime _dayAfter(DateTime day, int count) =>
    DateTime(day.year, day.month, day.day + count);

List<HoursBar> statsBars(List<StatsDay> days) {
  final used = [
    for (final day in days)
      if (day.hours > 0) day,
  ]..sort((a, b) => a.date.compareTo(b.date));
  if (used.isEmpty) return const [];
  final byDate = <DateTime, (double, double)>{};
  void add(DateTime key, StatsDay day) {
    final billable = min(day.billableHours, day.hours);
    final (a, b) = byDate[key] ?? (0.0, 0.0);
    byDate[key] = (a + billable, b + day.hours - billable);
  }

  final first = used.first.date;
  final last = used.last.date;
  if (_dayAfter(first, _maxDays).isAfter(last)) {
    for (final day in used) {
      add(day.date, day);
    }
    final format = DateFormat('d MMM', 'ru');
    return [
      for (var date = first; !date.isAfter(last); date = _dayAfter(date, 1))
        HoursBar(
          label: format.format(date),
          billable: byDate[date]?.$1 ?? 0,
          nonBillable: byDate[date]?.$2 ?? 0,
        ),
    ];
  }
  DateTime monday(DateTime date) => _dayAfter(date, 1 - date.weekday);
  for (final day in used) {
    add(monday(day.date), day);
  }
  return projectHoursBars([
    for (
      var week = monday(first);
      !week.isAfter(last);
      week = _dayAfter(week, 7)
    )
      ProjectWeek(
        start: week,
        billable: byDate[week]?.$1 ?? 0,
        nonBillable: byDate[week]?.$2 ?? 0,
      ),
  ]);
}

({double average, StatsDay peak})? statsPace(List<StatsDay> days) {
  final used = [
    for (final day in days)
      if (day.hours > 0) day,
  ];
  if (used.isEmpty) return null;
  final sum = used.fold(0.0, (sum, day) => sum + day.hours);
  return (
    average: sum / used.length,
    peak: used.reduce((a, b) => b.hours > a.hours ? b : a),
  );
}

List<StatsMoney> statsMoneyByCurrency(List<StatsRow> rows) {
  final sums = <String, (double, double)>{};
  for (final row in rows) {
    if (row.amount != 0) {
      final (amount, paid) = sums[row.currency] ?? (0.0, 0.0);
      sums[row.currency] = (amount + row.amount, paid);
    }
    if (row.paid != 0) {
      final (amount, paid) = sums[row.paidCurrency] ?? (0.0, 0.0);
      sums[row.paidCurrency] = (amount, paid + row.paid);
    }
  }
  return [
    for (final MapEntry(:key, :value) in sums.entries)
      StatsMoney(key, value.$1, value.$2),
  ]..sort((a, b) => a.currency.compareTo(b.currency));
}

(String title, String note) statsRowText(
  StatsRow row,
  StatsKind kind, {
  required bool withPeriod,
}) {
  final (title, details) = switch (kind) {
    StatsKind.project => (row.person, [row.task]),
    StatsKind.team => (row.person, [row.project, row.task]),
    StatsKind.person => (row.project, [row.client, row.task]),
  };
  return (
    title.isEmpty ? 'Без названия' : title,
    [
      for (final part in [...details, if (withPeriod) row.period])
        if (part.isNotEmpty && part != '—') part,
    ].join(' · '),
  );
}

bool statsRowsSpanMonths(List<StatsRow> rows) =>
    {for (final row in rows) row.period}.length > 1;
