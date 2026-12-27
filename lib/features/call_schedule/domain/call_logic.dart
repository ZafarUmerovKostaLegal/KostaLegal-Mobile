import '../../../core/auth/org_roles.dart';
import '../../auth/domain/entities/user.dart';
import 'call_models.dart';

const defaultCalendarId = 'default';

String callYmd(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

DateTime callDay(DateTime date) => DateTime(date.year, date.month, date.day);

final _kosta = RegExp(r'kosta\s*-?\s*legal', caseSensitive: false);

bool isKostaCalendar(String name) => _kosta.hasMatch(name);

List<CallCalendar> calendarOptions(List<CallCalendar> calendars) {
  const main = CallCalendar(id: defaultCalendarId, name: 'Основной календарь');
  final kosta = [
    for (final row in calendars)
      if (isKostaCalendar(row.name))
        CallCalendar(id: row.id, name: 'Kosta Legal'),
  ];
  final other = [
    for (final row in calendars)
      if (!isKostaCalendar(row.name)) row,
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return [...kosta, main, ...other];
}

String callPlural(int count, String one, String few, String many) {
  final tens = count % 100;
  final units = count % 10;
  if (units == 1 && tens != 11) return one;
  if (units >= 2 && units <= 4 && (tens < 10 || tens >= 20)) return few;
  return many;
}

String callCountLabel(int count) =>
    '$count ${callPlural(count, 'событие', 'события', 'событий')}';

String callDuration(int minutes) {
  if (minutes <= 0) return '';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return [if (hours > 0) '$hours ч', if (rest > 0) '$rest мин'].join(' ');
}

String callTime(CallEvent event) => event.allDay
    ? 'Весь день'
    : '${event.start.hour.toString().padLeft(2, '0')}:'
          '${event.start.minute.toString().padLeft(2, '0')}';

String callFileSize(int bytes) {
  if (bytes < 1024) return '$bytes Б';
  final kilobytes = bytes / 1024;
  if (kilobytes < 1024) {
    return '${kilobytes.toStringAsFixed(kilobytes < 10 ? 1 : 0)} КБ';
  }
  final megabytes = kilobytes / 1024;
  return '${megabytes.toStringAsFixed(megabytes < 10 ? 1 : 0)} МБ';
}

final _outlook = RegExp(
  r'outlook\.(office|live)\.com|\.office\.com/|office365\.com'
  r'|microsoft365\.com/(outlook|mail|calendar)',
  caseSensitive: false,
);

String callLinkLabel(CallLink link) => switch (link.kind) {
  'zoom' => 'Открыть в Zoom',
  'teams' => 'Открыть в Microsoft Teams',
  'meet' => 'Открыть в Google Meet',
  'webex' => 'Открыть в Webex',
  'goto' => 'Открыть в GoTo Meeting',
  'webrtc' => 'Открыть встречу в браузере',
  _ when _outlook.hasMatch(link.url) => 'Открыть в Outlook',
  _ => 'Открыть ссылку на встречу',
};

Uri? safeCallUri(String url) {
  final uri = Uri.tryParse(url.trim());
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
  return uri.userInfo.isEmpty ? uri : null;
}

Map<String, List<CallEvent>> callsByDay(List<CallEvent> events) {
  final days = <String, List<CallEvent>>{};
  for (final event in events) {
    days.putIfAbsent(callYmd(event.start), () => []).add(event);
  }
  for (final list in days.values) {
    list.sort((a, b) => a.start.compareTo(b.start));
  }
  return days;
}

String? callDraftProblem(CallDraft draft) {
  if (draft.subject.trim().isEmpty) return 'Укажите тему';
  if (!draft.end.isAfter(draft.start)) {
    return 'Окончание должно быть позже начала';
  }
  return null;
}

bool canDeleteCallFile(CallDayFile file, User? user) =>
    user != null &&
    (file.uploadedBy == user.id || canAccessAdminOnlyModules(user.role));
