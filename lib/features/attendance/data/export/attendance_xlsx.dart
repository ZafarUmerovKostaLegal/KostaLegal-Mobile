import 'dart:typed_data';

import '../../../../core/export/xlsx.dart';
import '../../domain/entities/attendance_row.dart';
import '../../domain/entities/attendance_status.dart';
import '../../domain/entities/daily_attendance_report.dart';
import '../../domain/utils/attendance_logic.dart';

const _line = 'CBD5E1';
const _late = 'FFEB9C';
const _absent = 'FFC7CE';
const _present = 'C6EFCE';

const _title = XlsxStyle(size: 14, bold: true);
const _note = XlsxStyle(size: 11, fill: 'F8FAFC');
const _head = XlsxStyle(
  size: 11,
  bold: true,
  color: 'FFFFFF',
  fill: '1E3A5F',
  border: _line,
  align: XlsxAlign.center,
  wrap: true,
);

XlsxCell _cell(
  Object? value, {
  String? fill,
  XlsxAlign align = XlsxAlign.left,
  bool wrap = false,
}) => XlsxCell(
  value,
  XlsxStyle(size: 11, border: _line, fill: fill, align: align, wrap: wrap),
);

XlsxCell _center(Object? value, {String? fill}) =>
    _cell(value, fill: fill, align: XlsxAlign.center);

XlsxRow _header(List<String> labels) =>
    XlsxRow([for (final label in labels) XlsxCell(label, _head)], height: 30);

XlsxRow _wide(String text, XlsxStyle style, int columns) => XlsxRow([
  for (var i = 0; i < columns; i++) XlsxCell(i == 0 ? text : null, style),
]);

String _dot(String ymd) => ymd.split('-').reversed.join('.');

String _statusLabel(AttendanceStatus status) => switch (status) {
  AttendanceStatus.presentOnTime => 'Вовремя',
  AttendanceStatus.late => 'Опоздал',
  AttendanceStatus.absent => 'Не пришёл',
};

String? _statusFill(AttendanceStatus status) => switch (status) {
  AttendanceStatus.presentOnTime => null,
  AttendanceStatus.late => _late,
  AttendanceStatus.absent => _absent,
};

Uint8List buildAttendancePeriodXlsx({
  required String dateFrom,
  required String dateTo,
  required List<AttendanceRow> rows,
  required DateTime now,
}) {
  const summaryLabels = [
    'Сотрудник',
    'Должность',
    'Рабочих дней',
    'Пришёл',
    'Вовремя',
    'Опозданий',
    'Не пришёл',
    'Без отметки ухода',
    'Ср. приход',
    'Ср. уход',
    'Самый поздний приход',
    'Всего часов',
  ];
  final people = summarizeByEmployee(rows, now)
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  final days = [...rows]
    ..sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0
          ? byDate
          : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  XlsxRow day(AttendanceRow row) {
    final status = statusOf(row);
    final worked = workedTime(row, now);
    final hours = formatWorked(worked.duration);
    return XlsxRow([
      _center(_dot(row.date)),
      _center(weekdayShort(row.date)),
      _cell(row.name),
      _center(_statusLabel(status), fill: _statusFill(status)),
      _center(formatAttendanceTime(row.firstTime)),
      _center(
        worked.noExit
            ? 'нет отметки'
            : formatAttendanceTime(worked.ongoing ? null : row.lastTime),
      ),
      _center(worked.ongoing ? '$hours (в офисе)' : hours),
      _cell(row.explanationText ?? '', wrap: true),
    ]);
  }

  return buildXlsx([
    XlsxSheet(
      name: 'Сводка',
      widths: const [32, 24, 13, 10, 10, 12, 12, 16, 11, 11, 18, 12],
      frozenRows: 3,
      merges: ['A1:${xlsxColumn(summaryLabels.length - 1)}1'],
      rows: [
        _wide(
          'Посещаемость за период ${_dot(dateFrom)} — ${_dot(dateTo)}',
          _title,
          summaryLabels.length,
        ),
        const XlsxRow([]),
        _header(summaryLabels),
        for (final p in people)
          XlsxRow([
            _cell(p.name),
            _cell(p.subtitle),
            _center(p.days),
            _center(p.present),
            _center(p.onTime),
            _center(p.late, fill: p.late > 0 ? _late : null),
            _center(p.absent, fill: p.absent > 0 ? _absent : null),
            _center(p.noExit),
            _center(formatMinuteOfDay(p.avgArrival)),
            _center(formatMinuteOfDay(p.avgDeparture)),
            _center(formatMinuteOfDay(p.latestArrival?.toDouble())),
            _center(formatWorked(p.worked)),
          ]),
      ],
    ),
    XlsxSheet(
      name: 'По дням',
      widths: const [12, 8, 32, 12, 9, 13, 18, 40],
      frozenRows: 1,
      rows: [
        _header(const [
          'Дата',
          'День недели',
          'Сотрудник',
          'Статус',
          'Приход',
          'Уход',
          'Часы',
          'Комментарий',
        ]),
        for (final row in days) day(row),
      ],
    ),
  ]);
}

Uint8List buildAttendanceEmployeeXlsx({
  required String name,
  required String dateFrom,
  required String dateTo,
  required List<AttendanceRow> rows,
  List<AttendanceRecord>? marks,
}) {
  const labels = [
    'Дата',
    'День недели',
    'Первая отметка',
    'Последняя отметка',
    'Интервал',
    'Всего отметок',
    'Статус',
  ];
  final byDate = <String, AttendanceRow>{};
  for (final row in rows) {
    final known = byDate[row.date];
    if (known == null || known.firstTime == null && row.firstTime != null) {
      byDate[row.date] = row;
    }
  }
  final counts = <String, int>{};
  for (final mark in marks ?? const <AttendanceRecord>[]) {
    if (mark.time case final time?) {
      counts.update(toYmd(time.toLocal()), (n) => n + 1, ifAbsent: () => 1);
    }
  }
  final days = [
    for (final day in daysInclusive(dateFrom, dateTo))
      if (!isWeekendYmd(day) || byDate[day]?.firstTime != null) day,
  ];
  Duration? interval(String day) {
    final row = byDate[day];
    final (first, last) = (row?.firstTime, row?.lastTime);
    return first == null || last == null || !last.isAfter(first)
        ? null
        : last.difference(first);
  }

  final intervals = [for (final day in days) ?interval(day)];
  final total = intervals.fold(Duration.zero, (sum, d) => sum + d);
  final marked = days.where((day) => byDate[day]?.firstTime != null).length;
  String time(DateTime? value) =>
      value == null ? '' : formatAttendanceTime(value);

  final width = labels.length;
  final last = xlsxColumn(width - 1);
  final footer = 5 + days.length + 2;
  final sorted = [...?marks]
    ..sort((a, b) => (a.time ?? DateTime(0)).compareTo(b.time ?? DateTime(0)));
  return buildXlsx([
    XlsxSheet(
      name: 'Посещаемость',
      widths: const [14, 16, 16, 18, 12, 14, 16],
      frozenRows: 5,
      merges: ['A1:${last}1', 'A3:${last}3', 'A$footer:$last$footer'],
      rows: [
        _wide('Таблица посещаемости — $name', _title, width),
        const XlsxRow([]),
        _wide(
          'Период: ${_dot(dateFrom)}–${_dot(dateTo)}    '
          'Дней: ${days.length}    С отметками: $marked    '
          'Без отметок: ${days.length - marked}',
          _note,
          width,
        ),
        const XlsxRow([]),
        _header(labels),
        for (final day in days)
          () {
            final row = byDate[day];
            final present = row?.firstTime != null;
            final worked = interval(day);
            return XlsxRow([
              _center(_dot(day)),
              _cell(formatDayHeading(day).split(',').first),
              _center(time(row?.firstTime)),
              _center(time(row?.lastTime)),
              _center(worked == null ? '' : formatWorked(worked)),
              _center(marks == null ? '' : counts[day] ?? 0),
              _cell(
                present ? 'Есть отметки' : 'Нет отметок',
                fill: present ? _present : _absent,
              ),
            ]);
          }(),
        const XlsxRow([]),
        _wide(
          'Суммарный интервал: ${formatWorked(total)}    Средний интервал: '
          '${intervals.isEmpty ? '—' : formatWorked(total ~/ intervals.length)}',
          _note,
          width,
        ),
      ],
    ),
    if (sorted.isNotEmpty)
      XlsxSheet(
        name: 'Исходные отметки',
        widths: const [14, 10, 26, 18, 18, 16, 18],
        frozenRows: 1,
        rows: [
          _header(const [
            'Дата',
            'Время',
            'Имя',
            'Person ID',
            'Точка',
            'Статус',
            'Камера',
          ]),
          for (final mark in sorted)
            () {
              final at = mark.time?.toLocal();
              return XlsxRow([
                _center(at == null ? '' : _dot(toYmd(at))),
                _center(
                  at == null
                      ? ''
                      : '${formatAttendanceTime(at)}:'
                            '${'${at.second}'.padLeft(2, '0')}',
                ),
                _cell(mark.name),
                _cell(mark.personId),
                _cell(mark.checkpoint),
                _cell(mark.status),
                _cell(mark.cameraIp),
              ]);
            }(),
        ],
      ),
  ]);
}
