String _two(int n) => n.toString().padLeft(2, '0');

const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
const _weekdaysFull = [
  'Понедельник',
  'Вторник',
  'Среда',
  'Четверг',
  'Пятница',
  'Суббота',
  'Воскресенье',
];
const _months = [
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

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String formatClock(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

String formatListTime(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  if (isSameDay(t, n)) return formatClock(t);
  final days = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(t.year, t.month, t.day)).inDays;
  if (days < 7) return _weekdays[t.weekday - 1];
  return '${_two(t.day)}.${_two(t.month)}.${_two(t.year % 100)}';
}

String formatFullStamp(DateTime t) =>
    '${t.day} ${_months[t.month - 1]} ${t.year} г., ${formatClock(t)}';

String formatBusinessDate(DateTime t) =>
    '${_weekdaysFull[t.weekday - 1]}, ${t.day} ${_months[t.month - 1]} ${t.year}';

String formatDayLabel(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  if (isSameDay(t, n)) return 'Сегодня';
  if (isSameDay(t, n.subtract(const Duration(days: 1)))) return 'Вчера';
  final base = '${t.day} ${_months[t.month - 1]}';
  return t.year == n.year ? base : '$base ${t.year}';
}

String plural(int n, String one, String few, String many) {
  final m10 = n % 10;
  final m100 = n % 100;
  if (m10 == 1 && m100 != 11) return '$n $one';
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return '$n $few';
  return '$n $many';
}

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes Б';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.round()} КБ';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(1).replaceAll('.', ',')} МБ';
  return '${(mb / 1024).toStringAsFixed(1).replaceAll('.', ',')} ГБ';
}

String formatDuration(Duration d) =>
    '${d.inMinutes}:${_two(d.inSeconds.remainder(60))}';
