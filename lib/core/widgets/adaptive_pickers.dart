import 'package:flutter/cupertino.dart'
    show CupertinoDatePicker, CupertinoDatePickerMode;
import 'package:flutter/material.dart';

import '../platform/app_platform.dart';
import 'adaptive_controls.dart';
import 'app_sheet.dart';

DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime _clampDay(DateTime date, DateTime first, DateTime last) {
  final day = _day(date);
  if (day.isBefore(first)) return first;
  return day.isAfter(last) ? last : day;
}

Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
}) {
  if (!AppPlatform.isCupertino) {
    return showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: helpText,
    );
  }
  final first = _day(firstDate);
  final last = _day(lastDate);
  var picked = _clampDay(initialDate, first, last);
  return showAppSheet<DateTime>(
    context: context,
    builder: (sheet) => _PickerSheet(
      title: helpText ?? 'Дата',
      onDone: () => Navigator.pop(sheet, picked),
      child: _DayWheel(
        initial: picked,
        first: first,
        last: last,
        onChanged: (day) => picked = day,
      ),
    ),
  );
}

Future<TimeOfDay?> showAppTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  TransitionBuilder? builder,
}) {
  if (!AppPlatform.isCupertino) {
    return showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: builder,
    );
  }
  var picked = initialTime;
  return showAppSheet<TimeOfDay>(
    context: context,
    builder: (sheet) => _PickerSheet(
      title: 'Время',
      onDone: () => Navigator.pop(sheet, picked),
      child: SizedBox(
        height: 216,
        child: CupertinoDatePicker(
          mode: CupertinoDatePickerMode.time,
          use24hFormat: true,
          initialDateTime: DateTime(
            2000,
            1,
            1,
            initialTime.hour,
            initialTime.minute,
          ),
          onDateTimeChanged: (time) => picked = TimeOfDay.fromDateTime(time),
        ),
      ),
    ),
  );
}

Future<DateTimeRange?> showAppDateRangePicker({
  required BuildContext context,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTimeRange? initialDateRange,
  String? helpText,
  String? saveText,
}) {
  if (!AppPlatform.isCupertino) {
    return showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDateRange: initialDateRange,
      helpText: helpText,
      saveText: saveText,
    );
  }
  final first = _day(firstDate);
  final last = _day(lastDate);
  final today = DateTime.now();
  return showAppSheet<DateTimeRange>(
    context: context,
    builder: (_) => _RangeSheet(
      title: helpText ?? 'Период',
      doneLabel: saveText ?? 'Готово',
      first: first,
      last: last,
      start: _clampDay(initialDateRange?.start ?? today, first, last),
      end: _clampDay(initialDateRange?.end ?? today, first, last),
    ),
  );
}

class _PickerSheet extends StatelessWidget {
  const _PickerSheet({
    required this.title,
    required this.child,
    required this.onDone,
    this.doneLabel = 'Готово',
  });

  final String title;
  final Widget child;
  final VoidCallback onDone;
  final String doneLabel;

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(title: title),
    body: child,
    footer: AppSheetFooterButtons(primaryLabel: doneLabel, onPrimary: onDone),
  );
}

class _DayWheel extends StatelessWidget {
  const _DayWheel({
    super.key,
    required this.initial,
    required this.first,
    required this.last,
    required this.onChanged,
  });

  final DateTime initial;
  final DateTime first;
  final DateTime last;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 216,
    child: CupertinoDatePicker(
      mode: CupertinoDatePickerMode.date,
      initialDateTime: initial,
      minimumDate: first,
      maximumDate: last,
      minimumYear: first.year,
      maximumYear: last.year,
      onDateTimeChanged: (date) => onChanged(_clampDay(date, first, last)),
    ),
  );
}

class _RangeSheet extends StatefulWidget {
  const _RangeSheet({
    required this.title,
    required this.doneLabel,
    required this.first,
    required this.last,
    required this.start,
    required this.end,
  });

  final String title;
  final String doneLabel;
  final DateTime first;
  final DateTime last;
  final DateTime start;
  final DateTime end;

  @override
  State<_RangeSheet> createState() => _RangeSheetState();
}

class _RangeSheetState extends State<_RangeSheet> {
  late DateTime _start = widget.start;
  late DateTime _end = widget.end;
  bool _editingEnd = false;

  void _onDay(DateTime day) => setState(() {
    if (_editingEnd) {
      _end = day;
      if (_start.isAfter(day)) _start = day;
    } else {
      _start = day;
      if (_end.isBefore(day)) _end = day;
    }
  });

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatShortDate;
    return _PickerSheet(
      title: widget.title,
      doneLabel: widget.doneLabel,
      onDone: () =>
          Navigator.pop(context, DateTimeRange(start: _start, end: _end)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSegmentedControl<bool>(
            segments: [
              ButtonSegment(value: false, label: Text('С ${format(_start)}')),
              ButtonSegment(value: true, label: Text('По ${format(_end)}')),
            ],
            selected: {_editingEnd},
            onSelectionChanged: (value) =>
                setState(() => _editingEnd = value.single),
          ),
          _DayWheel(
            key: ValueKey(_editingEnd),
            initial: _editingEnd ? _end : _start,
            first: widget.first,
            last: widget.last,
            onChanged: _onDay,
          ),
        ],
      ),
    );
  }
}
