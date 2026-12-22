import 'package:equatable/equatable.dart';

abstract final class TimesheetDates {
  static String ymd(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  static DateTime parseYmd(String s) {
    final parts = s.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime addDays(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days);

  static DateTime startOfWeek(DateTime d) => addDays(d, 1 - d.weekday);

  static DateTime endOfWeek(DateTime d) => addDays(startOfWeek(d), 6);

  static DateTime shift(DateTime d, TimesheetViewMode mode, int delta) =>
      switch (mode) {
        TimesheetViewMode.calendar => DateTime(d.year, d.month + delta, 1),
        TimesheetViewMode.week => addDays(d, delta * 7),
        TimesheetViewMode.day => addDays(d, delta),
      };

  static const monthsShort = [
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

  static const monthsFull = [
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];

  static const monthsNominative = [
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

  static const weekdaysShort = ['ПН', 'ВТ', 'СР', 'ЧТ', 'ПТ', 'СБ', 'ВС'];

  static const weekdaysFull = [
    'Понедельник',
    'Вторник',
    'Среда',
    'Четверг',
    'Пятница',
    'Суббота',
    'Воскресенье',
  ];

  static String formatDayHeading(DateTime d) {
    return '${weekdaysShort[d.weekday - 1].toLowerCase()}, '
        '${d.day} ${monthsShort[d.month - 1]}';
  }

  static String formatDayTitle(DateTime d) =>
      '${d.day} ${monthsFull[d.month - 1]}';

  static String formatWeekdayFull(DateTime d) => weekdaysFull[d.weekday - 1];

  static String formatDayNavTitle(DateTime d) {
    final month = monthsFull[d.month - 1];
    final capped = '${month[0].toUpperCase()}${month.substring(1)}';
    return '${weekdaysFull[d.weekday - 1]}, ${d.day} $capped';
  }

  static String formatNavTitle(DateTime d, TimesheetViewMode mode) =>
      switch (mode) {
        TimesheetViewMode.day => formatDayNavTitle(d),
        TimesheetViewMode.week => formatWeekRange(startOfWeek(d)),
        TimesheetViewMode.calendar =>
          '${monthsNominative[d.month - 1]} ${d.year}',
      };

  static String formatWeekRange(DateTime weekStart) {
    final end = addDays(weekStart, 6);
    return '${weekStart.day}.${weekStart.month.toString().padLeft(2, '0')} – '
        '${end.day}.${end.month.toString().padLeft(2, '0')}.${end.year}';
  }

  static String formatClock(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final h = safe ~/ 3600;
    final m = (safe % 3600) ~/ 60;
    return '$h:${m.toString().padLeft(2, '0')}';
  }

  static String formatHms(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final h = safe ~/ 3600;
    final m = (safe % 3600) ~/ 60;
    final s = safe % 60;
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

enum TimesheetViewMode { day, week, calendar }

const int kWeeklyNormSeconds = 35 * 3600;

class TimesheetLoadParams extends Equatable {
  const TimesheetLoadParams({
    required this.authUserId,
    required this.anchorDate,
    required this.viewMode,
  });

  final int authUserId;
  final DateTime anchorDate;
  final TimesheetViewMode viewMode;

  @override
  List<Object?> get props => [authUserId, anchorDate, viewMode];
}
