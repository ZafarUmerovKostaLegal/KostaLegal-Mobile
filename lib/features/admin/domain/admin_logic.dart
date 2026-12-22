import 'dart:math';

import 'package:intl/intl.dart';

import '../../../core/auth/org_roles.dart';
import '../../attendance/domain/entities/attendance_row.dart';
import '../../attendance/domain/entities/attendance_status.dart';
import '../../attendance/domain/entities/daily_attendance_report.dart';
import '../../attendance/domain/entities/workday_settings.dart';
import '../../auth/domain/entities/user.dart';
import '../../time_tracking/domain/tt_access.dart';
import 'admin_models.dart';

const mainAdminRole = 'Главный администратор';
const adminRoles = [
  mainAdminRole,
  'Администратор',
  'Сотрудник',
  'IT отдел',
  'Партнер',
  'Офис менеджер',
];
const fallbackPositions = [
  'Business Development Manager',
  'Contracts and BD Assistant',
  'Accountant',
  'Office Manager',
  'Associate',
  'Contracts Manager',
  'Counsel',
  'Junior Associate',
  'Partner',
  'IT specialist',
  'Senior Associate',
  'Trainee',
];
const rateCurrencies = ['USD', 'UZS', 'EUR', 'RUB', 'GBP'];
const capacityOptions = [20, 25, 30, 35, 40, 45, 50];
const _maxPeriodDays = 3650;

final _spaces = RegExp(r'\s+');
final _initialLetters = RegExp('[^A-ZА-Я]');

String _key(String text) =>
    text.trim().toLowerCase().replaceAll('ё', 'е').replaceAll(_spaces, ' ');

int _byText(String a, String b) => _key(a).compareTo(_key(b));

bool isMainAdmin(String? role) =>
    normalizeOrgRoleKey(role) == normalizeOrgRoleKey(mainAdminRole);

class AdminAccess {
  const AdminAccess(this.user);

  final User? user;

  int? get userId => user?.id;
  bool get mainAdmin => isMainAdmin(user?.role);
  bool get canManageUsers => canAccessAdminPanel(user?.role, user?.position);
  bool get canManageCostRates => canManageUsers;
  bool get canManageBillableRates =>
      canManageUsers ||
      user?.permissions['hourly_rates_can_manage'] == true ||
      canManageTimeManagerClients(user?.role, user?.position);
  bool get canManageProjects =>
      canManageTimeManagerClients(user?.role, user?.position) ||
      (user?.timeTrackingRole ?? '').trim().toLowerCase() == 'manager';

  bool canManageRates(RateKind kind) => switch (kind) {
    RateKind.billable => canManageBillableRates,
    RateKind.cost => canManageCostRates,
  };
}

bool isMainAdminTaken(AdminUsersSummary summary) => summary.roles.entries.any(
  (entry) => entry.value > 0 && isMainAdmin(entry.key),
);

List<String> assignableRoles(AdminAccess access, AdminUsersSummary summary) => [
  for (final role in adminRoles)
    if (role != mainAdminRole || access.mainAdmin || !isMainAdminTaken(summary))
      role,
];

String? userChangeProblem(AdminAccess access, AdminUser target) {
  if (!access.canManageUsers) return 'Недостаточно прав для изменений';
  if (isMainAdmin(target.role) && !access.mainAdmin) {
    return 'Главного администратора может изменить только он сам';
  }
  return null;
}

String? roleChangeProblem(AdminAccess access, AdminUser target, String role) {
  if (isMainAdmin(target.role) &&
      target.id == access.userId &&
      !isMainAdmin(role)) {
    return 'Нельзя снять роль с себя. Передайте её другому сотруднику, и ваша '
        'роль сменится сама';
  }
  return userChangeProblem(access, target);
}

String? roleChangeWarning(AdminAccess access, AdminUser target, String role) {
  if (!isMainAdmin(role)) return null;
  return access.mainAdmin && target.id != access.userId
      ? 'Вы передаёте роль «Главный администратор». После подтверждения ваша '
            'роль станет «Партнер». Главный администратор в системе может быть '
            'только один.'
      : 'Главный администратор назначается один раз. Дальше передать эту роль '
            'сможет только он сам.';
}

bool _hasPosition(AdminUser user) => (user.position ?? '').trim().isNotEmpty;

String? ttRoleChangeProblem(AdminUser target, TimeTrackingRole role) =>
    role != TimeTrackingRole.none && !_hasPosition(target)
    ? 'Сначала укажите должность: без неё доступ к учёту времени не выдаётся'
    : null;

String? positionChangeProblem(AdminUser target, String? position) =>
    (position ?? '').trim().isEmpty && target.ttRole != TimeTrackingRole.none
    ? 'Должность нельзя убрать, пока есть роль в учёте времени'
    : null;

List<String> positionCatalog(
  List<String> fromServer,
  Iterable<AdminUser> users,
) {
  final seen = <String>{};
  final result = <String>[];
  void add(String? value) {
    final text = (value ?? '').trim();
    if (text.isNotEmpty && seen.add(text.toLowerCase())) result.add(text);
  }

  fromServer.forEach(add);
  fallbackPositions.forEach(add);
  for (final user in users) {
    add(user.position);
  }
  return result..sort(_byText);
}

List<String> searchText(List<String> values, String query) {
  final text = _key(query);
  return text.isEmpty
      ? values
      : [
          for (final value in values)
            if (_key(value).contains(text)) value,
        ];
}

String userInitials(AdminUser user) {
  if (user.initials.length >= 3) return user.initials;
  final parts = user.title
      .split(_spaces)
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => String.fromCharCode(part.runes.first).toUpperCase());
  return parts.isEmpty ? '?' : parts.join();
}

String normalizeInitials(String raw) {
  final letters = raw
      .toUpperCase()
      .replaceAll('Ё', 'Е')
      .replaceAll(_initialLetters, '');
  return letters.substring(0, min(letters.length, 8));
}

String? initialsProblem(String normalized) =>
    normalized.isNotEmpty && normalized.length < 3
    ? 'Нужно от 3 до 8 букв или пустое поле'
    : null;

double? parseAmount(String raw) {
  final value = double.tryParse(
    raw.trim().replaceAll(_spaces, '').replaceAll(',', '.'),
  );
  return value == null || !value.isFinite ? null : value;
}

double? parseCapacity(String raw) {
  final value = parseAmount(raw);
  return value == null || value <= 0 || value > 168 ? null : value;
}

String formatNumber(double value) {
  final text = value.toStringAsFixed(2);
  return text.replaceFirst(RegExp(r'\.?0+$'), '');
}

String formatMoney(double amount, String currency) {
  final parts = formatNumber(amount).split('.');
  final whole = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => '\u00A0',
  );
  final fraction = parts.length > 1 ? ',${parts[1].padRight(2, '0')}' : '';
  return '$whole$fraction\u00A0$currency';
}

String formatHours(double hours) {
  final minutes = (hours * 60).round();
  return '${minutes ~/ 60}:${'${minutes % 60}'.padLeft(2, '0')}';
}

String toIsoDay(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

String formatDay(String iso) {
  final date = DateTime.tryParse(iso);
  return date == null ? iso : DateFormat('dd.MM.yyyy').format(date);
}

String? dayBefore(String iso) {
  final date = DateTime.tryParse(iso);
  return date == null
      ? null
      : toIsoDay(DateTime(date.year, date.month, date.day - 1));
}

String ratePeriod(UserRate rate) => switch ((rate.from, rate.to)) {
  (null, null) => 'Без ограничения по датам',
  (final from?, null) => 'с ${formatDay(from)}',
  (null, final to?) => 'до ${formatDay(to)}',
  (final from?, final to?) => '${formatDay(from)} – ${formatDay(to)}',
};

bool rateIsCurrent(UserRate rate, String today) =>
    (rate.from ?? today).compareTo(today) <= 0 &&
    (rate.to ?? today).compareTo(today) >= 0;

bool _overlaps(String? aFrom, String? aTo, String? bFrom, String? bTo) =>
    (aFrom ?? '0000').compareTo(bTo ?? '9999') <= 0 &&
    (bFrom ?? '0000').compareTo(aTo ?? '9999') <= 0;

Iterable<UserRate> _sameScope(
  List<UserRate> rates,
  RateDraft draft,
  String? editingId,
) => rates.where(
  (rate) =>
      rate.id != editingId &&
      rate.kind == draft.kind &&
      rate.currency == draft.currency &&
      rate.projectId == draft.projectId,
);

class RateClosing {
  const RateClosing(this.rate, this.to);

  final UserRate rate;
  final String to;
}

RateClosing? rateToClose(List<UserRate> rates, RateDraft draft) {
  final start = draft.from;
  final end = start == null ? null : dayBefore(start);
  if (start == null || end == null) return null;
  UserRate? previous;
  for (final rate in _sameScope(rates, draft, null)) {
    final from = rate.from ?? '';
    final open =
        from.compareTo(start) < 0 &&
        (rate.to == null || rate.to!.compareTo(start) >= 0);
    if (open &&
        (previous == null || (previous.from ?? '').compareTo(from) < 0)) {
      previous = rate;
    }
  }
  return previous == null ? null : RateClosing(previous, end);
}

UserRate? overlappingRate(
  List<UserRate> rates,
  RateDraft draft, {
  String? editingId,
  String? closingId,
}) {
  for (final rate in _sameScope(rates, draft, editingId)) {
    if (rate.id != closingId &&
        _overlaps(draft.from, draft.to, rate.from, rate.to)) {
      return rate;
    }
  }
  return null;
}

String? rateProblem(
  List<UserRate> rates,
  RateDraft draft, {
  String? editingId,
  String? closingId,
}) {
  if (draft.amount <= 0) return 'Введите сумму больше нуля';
  final from = draft.from;
  final to = draft.to;
  if (from != null && to != null && from.compareTo(to) > 0) {
    return 'Дата начала позже даты окончания';
  }
  final conflict = overlappingRate(
    rates,
    draft,
    editingId: editingId,
    closingId: closingId,
  );
  return conflict == null
      ? null
      : 'Период пересекается со ставкой '
            '${formatMoney(conflict.amount, conflict.currency)} '
            '(${ratePeriod(conflict)})';
}

bool rateStartsNewPeriod(UserRate editing, RateDraft draft) =>
    draft.from != null &&
    draft.from != editing.from &&
    draft.currency == editing.currency;

List<UserRate> sortRates(
  Iterable<UserRate> rates,
  String Function(String projectId) projectLabel,
) => [...rates]
  ..sort((a, b) {
    final left = a.projectId;
    final right = b.projectId;
    if ((left == null) != (right == null)) return left == null ? -1 : 1;
    final byProject = left == null || right == null
        ? 0
        : _byText(projectLabel(left), projectLabel(right));
    return byProject != 0 ? byProject : (a.from ?? '').compareTo(b.from ?? '');
  });

List<AdminProject> sortProjects(Iterable<AdminProject> projects) =>
    [...projects]..sort((a, b) {
      if (a.active != b.active) return a.active ? -1 : 1;
      if (a.client.isEmpty != b.client.isEmpty) {
        return a.client.isEmpty ? 1 : -1;
      }
      final byClient = _byText(a.client, b.client);
      return byClient != 0 ? byClient : _byText(a.name, b.name);
    });

List<AdminProject> searchProjects(List<AdminProject> projects, String query) {
  final words = _key(query).split(' ');
  return [
    for (final project in projects)
      if (words.every(_key('${project.client} ${project.name}').contains))
        project,
  ];
}

List<AdminProject> assignedProjects(
  List<AdminProject> catalog,
  List<String> assignedIds,
) {
  final byId = {for (final project in catalog) project.id: project};
  return sortProjects([
    for (final id in assignedIds)
      byId[id] ??
          AdminProject(
            id: id,
            name: 'Неизвестный проект',
            client: 'Не найден в каталоге',
          ),
  ]);
}

List<AdminProject> projectsByStatus(
  List<AdminProject> projects,
  ProjectStatus status,
) => switch (status) {
  ProjectStatus.all => projects,
  ProjectStatus.active => [
    for (final project in projects)
      if (project.active) project,
  ],
  ProjectStatus.archived => [
    for (final project in projects)
      if (!project.active) project,
  ],
};

List<String> partnerProjectIds(List<AdminProject> catalog, int partnerId) => [
  for (final project in catalog)
    if (project.active && project.teamIds.contains(partnerId)) project.id,
];

bool projectIsActive({
  required bool archived,
  required bool paused,
  required String status,
  required String? end,
  required DateTime now,
}) {
  final key = status.trim().toLowerCase();
  if (archived || paused || key == 'archived' || key == 'paused') return false;
  final last = (end ?? '').trim();
  return last.isEmpty ||
      last
              .substring(0, min(last.length, 10))
              .compareTo(toIsoDay(now.toUtc())) >=
          0;
}

(String, String) periodRange(DateTime anchor, PeriodSpan span) {
  final y = anchor.year;
  final m = anchor.month;
  final d = anchor.day;
  final (from, to) = switch (span) {
    PeriodSpan.week => (
      DateTime(y, m, d - anchor.weekday + 1),
      DateTime(y, m, d - anchor.weekday + 7),
    ),
    PeriodSpan.month => (DateTime(y, m), DateTime(y, m + 1, 0)),
    PeriodSpan.quarter => (
      DateTime(y, (m - 1) ~/ 3 * 3 + 1),
      DateTime(y, (m - 1) ~/ 3 * 3 + 4, 0),
    ),
    PeriodSpan.year => (DateTime(y), DateTime(y, 12, 31)),
    PeriodSpan.all => (DateTime(y, m, d - _maxPeriodDays), anchor),
  };
  return (toIsoDay(from), toIsoDay(to));
}

DateTime shiftPeriod(DateTime anchor, PeriodSpan span, int step) =>
    switch (span) {
      PeriodSpan.week => DateTime(
        anchor.year,
        anchor.month,
        anchor.day + 7 * step,
      ),
      PeriodSpan.month => DateTime(anchor.year, anchor.month + step),
      PeriodSpan.quarter => DateTime(anchor.year, anchor.month + 3 * step),
      PeriodSpan.year => DateTime(anchor.year + step),
      PeriodSpan.all => anchor,
    };

String periodTitle(DateTime anchor, PeriodSpan span) {
  final (from, to) = periodRange(anchor, span);
  return switch (span) {
    PeriodSpan.week => '${_shortDay(from)} – ${_shortDay(to)}',
    PeriodSpan.month =>
      '${_capital(DateFormat('LLLL', 'ru').format(anchor))} ${anchor.year}',
    PeriodSpan.quarter =>
      '${(anchor.month - 1) ~/ 3 + 1} квартал ${anchor.year}',
    PeriodSpan.year => '${anchor.year} год',
    PeriodSpan.all => 'За всё время',
  };
}

String _shortDay(String iso) =>
    DateFormat('d MMM', 'ru').format(DateTime.parse(iso));

String _capital(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

String projectAccessError(String message) {
  final key = message.toLowerCase();
  final partnerRule =
      key.contains('партн') &&
      (message.contains('По проекту «') ||
          key.contains('среди пользователей') ||
          key.contains('с доступом к списанию') ||
          key.contains('должност'));
  if (!partnerRule) return message;
  final project = RegExp('По проекту «([^»]+)»').firstMatch(message)?.group(1);
  return '${project == null ? 'У проекта' : 'У проекта «$project»'} должен '
      'остаться хотя бы один сотрудник с должностью партнёра';
}

int _minutes(String time) {
  final parts = time.split(':').map(int.tryParse).toList();
  return parts.length < 2 ? 0 : (parts[0] ?? 0) * 60 + (parts[1] ?? 0);
}

LateReport buildLateReport({
  required List<AttendanceRecord> records,
  required List<AttendanceRow> daily,
  required WorkdaySettings workday,
}) {
  final first = <String, AttendanceRecord>{};
  for (final record in records) {
    final time = record.time;
    if (time == null) continue;
    final person = record.personId.trim().isEmpty
        ? _key(record.name)
        : record.personId.trim();
    final known = first[person]?.time;
    if (known == null || time.isBefore(known)) first[person] = record;
  }
  final byNumber = <String, AttendanceRow>{};
  final byName = <String, AttendanceRow>{};
  for (final row in daily) {
    if (row.status != AttendanceStatus.late) continue;
    final number = (row.cameraEmployeeNo ?? '').trim();
    if (number.isNotEmpty) byNumber[number] = row;
    byName[_key(row.name)] = row;
  }
  final border = _minutes(workday.startTime) + workday.lateMinutes;
  final late = <LateEmployee>[];
  for (final record in first.values) {
    final arrival = record.time!.toLocal();
    final minutes = arrival.hour * 60 + arrival.minute - border;
    if (minutes <= 0) continue;
    final row = byNumber[record.personId.trim()] ?? byName[_key(record.name)];
    late.add(
      LateEmployee(
        name: record.name.trim().isNotEmpty
            ? record.name.trim()
            : record.personId.trim().isEmpty
            ? 'Без имени'
            : record.personId.trim(),
        department: record.department.trim(),
        arrival: arrival,
        minutesLate: minutes,
        explanation: row?.explanationText,
        explanationPhoto: row?.explanationFileUrl,
      ),
    );
  }
  late.sort((a, b) {
    final order = b.minutesLate.compareTo(a.minutesLate);
    return order != 0 ? order : _byText(a.name, b.name);
  });
  return LateReport(total: first.length, late: late);
}
