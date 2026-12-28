library;

import '../../../../core/auth/org_roles.dart';
import '../entities/vacation_models.dart';

const vacationManagingPartnerEmail = 'aakhmadjonov@kostalegal.com';

bool isVacationManagingPartner(String? email, [String? configuredEmail]) {
  final target =
      ((configuredEmail ?? '').trim().isNotEmpty
              ? configuredEmail!.trim()
              : vacationManagingPartnerEmail)
          .toLowerCase();
  final mine = (email ?? '').trim().toLowerCase();
  return mine.isNotEmpty && mine == target;
}

bool _isMainAdmin(String? role) =>
    normalizeOrgRoleKey(role) == 'главный администратор';

bool canDecideVacationRequests(VacationViewer viewer) =>
    _isMainAdmin(viewer.role) ||
    isPartnerOrgRole(viewer.role, viewer.position) ||
    isVacationManagingPartner(viewer.email);

enum LeaveTone { pending, positive, negative, muted }

bool isDirectToManagingPartner(LeaveRequest r) =>
    isVacationManagingPartner(r.partnerEmail, r.managingPartnerEmail);

String leaveStatusLabel(LeaveRequest r) => switch (r.status) {
  LeaveStatus.pending =>
    isDirectToManagingPartner(r)
        ? 'У управляющего партнёра'
        : 'У курирующего партнёра',
  LeaveStatus.pendingFinal => 'У управляющего партнёра',
  LeaveStatus.approved => 'Утверждено',
  LeaveStatus.declined => 'Отклонено',
  LeaveStatus.cancelled => 'Отменено',
};

LeaveTone leaveTone(LeaveStatus s) => switch (s) {
  LeaveStatus.pending || LeaveStatus.pendingFinal => LeaveTone.pending,
  LeaveStatus.approved => LeaveTone.positive,
  LeaveStatus.declined => LeaveTone.negative,
  LeaveStatus.cancelled => LeaveTone.muted,
};

bool isAwaitingDecision(LeaveRequest r) =>
    r.status == LeaveStatus.pending || r.status == LeaveStatus.pendingFinal;

String? leaveWaitingFor(LeaveRequest r) => switch (r.status) {
  LeaveStatus.pending => r.partnerName,
  LeaveStatus.pendingFinal => r.managingPartnerName ?? 'управляющий партнёр',
  _ => null,
};

bool canDecideLeave(LeaveRequest r, VacationViewer viewer) =>
    switch (r.status) {
      LeaveStatus.pending => r.partnerUserId == viewer.id,
      LeaveStatus.pendingFinal => isVacationManagingPartner(
        viewer.email,
        r.managingPartnerEmail,
      ),
      _ => false,
    };

const fallbackLeaveKinds = [
  LeaveKind(code: 1, kind: 'annual_vacation', label: 'Ежегодный отпуск'),
  LeaveKind(code: 2, kind: 'sick_leave', label: 'Больничный'),
  LeaveKind(code: 3, kind: 'day_off', label: 'Неоплачиваемый отпуск'),
  LeaveKind(code: 5, kind: 'remote_work', label: 'Дистанционный режим'),
];

String leaveKindDescription(String kind) => switch (kind) {
  'annual_vacation' =>
    'Оплачиваемый отпуск в пределах доступного остатка. Одна из частей '
        'отпуска должна быть непрерывной — не менее 14 календарных дней.',
  'sick_leave' => 'Отсутствие по болезни. Укажите период нетрудоспособности.',
  'day_off' =>
    'Отпуск без сохранения заработной платы. Эти дни не вычитаются из '
        'остатка ежегодного отпуска.',
  'remote_work' => 'Работа вне офиса в течение согласованного периода.',
  _ => '',
};

enum AbsenceKey { annual, sick, dayOff, business, remote, redPass, other }

AbsenceKey absenceKeyOf(String? kind, int code) {
  switch (kind) {
    case 'annual_vacation':
      return AbsenceKey.annual;
    case 'sick_leave':
      return AbsenceKey.sick;
    case 'day_off':
      return AbsenceKey.dayOff;
    case 'business_trip':
      return AbsenceKey.business;
    case 'remote_work':
      return AbsenceKey.remote;
    case 'red_pass' || 'red_badge_pass' || 'red_permit':
      return AbsenceKey.redPass;
  }
  return switch (code) {
    1 => AbsenceKey.annual,
    2 => AbsenceKey.sick,
    3 => AbsenceKey.dayOff,
    4 => AbsenceKey.business,
    5 => AbsenceKey.remote,
    6 => AbsenceKey.redPass,
    _ => AbsenceKey.other,
  };
}

String absenceKeyLabel(AbsenceKey key) => switch (key) {
  AbsenceKey.annual => 'Ежегодный отпуск',
  AbsenceKey.sick => 'Больничный',
  AbsenceKey.dayOff => 'Неоплачиваемый отпуск',
  AbsenceKey.business => 'Командировка',
  AbsenceKey.remote => 'Дистанционный режим',
  AbsenceKey.redPass => 'Пропуск красного цвета',
  AbsenceKey.other => 'Отсутствие',
};

String leaveKindLabel(String kind, int code, [List<LeaveKind>? kinds]) {
  if (kind == 'day_off') return 'Неоплачиваемый отпуск';
  for (final k in kinds ?? fallbackLeaveKinds) {
    if (k.kind == kind) return k.label;
  }
  return absenceKeyLabel(absenceKeyOf(kind, code));
}

String vacationYmd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime vacationParseYmd(String ymd) {
  final p = ymd.split('T').first.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

int leaveDaysInclusive(String from, String to) {
  final a = vacationParseYmd(from);
  final b = vacationParseYmd(to);
  return DateTime.utc(
        b.year,
        b.month,
        b.day,
      ).difference(DateTime.utc(a.year, a.month, a.day)).inDays +
      1;
}

const ruMonths = [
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

const ruMonthsGenitive = [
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

const ruMonthsShort = [
  'янв',
  'фев',
  'мар',
  'апр',
  'мая',
  'июн',
  'июл',
  'авг',
  'сен',
  'окт',
  'ноя',
  'дек',
];

const ruWeekdays = [
  'понедельник',
  'вторник',
  'среда',
  'четверг',
  'пятница',
  'суббота',
  'воскресенье',
];

String formatVacationDate(String ymd, {bool withYear = true}) {
  final d = vacationParseYmd(ymd);
  final base = '${d.day} ${ruMonthsGenitive[d.month - 1]}';
  return withYear ? '$base ${d.year}' : base;
}

String formatVacationRange(String from, String to, {int? currentYear}) {
  final a = vacationParseYmd(from);
  final b = vacationParseYmd(to);
  final year =
      (currentYear != null && a.year == currentYear && b.year == a.year)
      ? ''
      : ' ${b.year}';
  if (from == to) return '${a.day} ${ruMonthsGenitive[a.month - 1]}$year';
  if (a.year == b.year && a.month == b.month) {
    return '${a.day}–${b.day} ${ruMonthsGenitive[a.month - 1]}$year';
  }
  final aYear = a.year != b.year ? ' ${a.year}' : '';
  return '${a.day} ${ruMonthsShort[a.month - 1]}$aYear – '
      '${b.day} ${ruMonthsShort[b.month - 1]}$year';
}

String vacationPlural(int n, String one, String few, String many) {
  final m10 = n % 10;
  final m100 = n % 100;
  if (m10 == 1 && m100 != 11) return one;
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
  return many;
}

String daysWord(int n) => '$n ${vacationPlural(n, 'день', 'дня', 'дней')}';

bool isWeekendDate(DateTime d) =>
    d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;

String? validateLeaveDraft({
  required String kind,
  required String? dateFrom,
  required String? dateTo,
  required int? partnerUserId,
  required LeaveBalance? balance,
  bool anyLength = false,
  bool employeeMissing = false,
}) {
  if (dateFrom == null || dateTo == null) {
    return 'Укажите дату начала и окончания.';
  }
  if (dateTo.compareTo(dateFrom) < 0) {
    return 'Дата окончания не может быть раньше даты начала.';
  }
  final days = leaveDaysInclusive(dateFrom, dateTo);
  if (days <= 0) return 'Проверьте выбранный период.';
  if (employeeMissing) {
    return 'Выберите сотрудника, за которого подаётся заявка.';
  }
  if (kind == 'annual_vacation' && balance != null) {
    if (days > balance.remainingDays) {
      return 'Недостаточно дней отпуска: доступно ${balance.remainingDays}, '
          'в заявке — $days.';
    }
    if (!anyLength &&
        !balance.continuousSatisfied &&
        days < balance.minContinuousDays &&
        days > balance.flexibleDaysRemaining) {
      return balance.flexibleDaysRemaining > 0
          ? 'Дробный ежегодный отпуск: осталось '
                '${balance.flexibleDaysRemaining} из '
                '${balance.flexibleDaysMax} дн., в заявке — $days. Иначе '
                'оформите непрерывные ${balance.minContinuousDays} дн. или '
                'неоплачиваемый отпуск.'
          : 'Дробные ${balance.flexibleDaysMax} дн. ежегодного отпуска '
                'исчерпаны. Оформите непрерывный отпуск не менее '
                '${balance.minContinuousDays} дн. либо выберите '
                'неоплачиваемый отпуск.';
    }
  }
  if (partnerUserId == null) {
    return 'Выберите курирующего партнёра для согласования.';
  }
  return null;
}

String annualRuleHint(LeaveBalance b, {bool anyLength = false}) {
  if (anyLength) {
    return 'Заявку за сотрудника можно оформить на любое число дней — в '
        'пределах остатка ${b.remainingDays} из ${b.entitledDays} дн. '
        'оплачиваемого отпуска.';
  }
  if (b.continuousSatisfied) {
    return 'Непрерывная часть отпуска уже оформлена — остаток '
        '${b.remainingDays} дн. можно брать частями.';
  }
  return b.flexibleDaysRemaining > 0
      ? 'Дробный ежегодный отпуск: ещё ${b.flexibleDaysRemaining} из '
            '${b.flexibleDaysMax} дн. (по 1–2–3…). Дальше — непрерывные '
            '${b.minContinuousDays} дн. или неоплачиваемый отпуск.'
      : 'Дробные ${b.flexibleDaysMax} дн. исчерпаны. Оформите непрерывный '
            'ежегодный отпуск не менее ${b.minContinuousDays} дн. либо '
            'выберите неоплачиваемый отпуск.';
}

Map<String, List<AbsenceDay>> absencesByDate(Iterable<AbsenceDay> days) {
  final out = <String, List<AbsenceDay>>{};
  for (final d in days) {
    final list = out.putIfAbsent(d.date, () => []);
    if (list.every((x) => x.employeeId != d.employeeId)) list.add(d);
  }
  for (final list in out.values) {
    list.sort((a, b) => a.name.compareTo(b.name));
  }
  return out;
}

List<int> peopleByMonth(Iterable<AbsenceDay> days, int year) {
  final sets = List.generate(12, (_) => <int>{});
  for (final d in days) {
    final date = vacationParseYmd(d.date);
    if (date.year == year) sets[date.month - 1].add(d.employeeId);
  }
  return [for (final s in sets) s.length];
}

class AbsenceRun {
  const AbsenceRun(this.from, this.to);

  final String from;
  final String to;

  int get days => leaveDaysInclusive(from, to);
}

AbsenceRun absenceRunAround(
  Map<String, List<AbsenceDay>> byDate,
  AbsenceDay day,
) {
  bool same(DateTime d) => (byDate[vacationYmd(d)] ?? const []).any(
    (x) =>
        x.employeeId == day.employeeId &&
        absenceKeyOf(x.kind, x.kindCode) ==
            absenceKeyOf(day.kind, day.kindCode),
  );
  var start = vacationParseYmd(day.date);
  var end = start;
  while (same(start.subtract(const Duration(days: 1)))) {
    start = start.subtract(const Duration(days: 1));
  }
  while (same(end.add(const Duration(days: 1)))) {
    end = end.add(const Duration(days: 1));
  }
  return AbsenceRun(vacationYmd(start), vacationYmd(end));
}

LeaveRequest? nearestLeave(Iterable<LeaveRequest> mine, String today) {
  final upcoming =
      mine
          .where(
            (r) =>
                (r.status == LeaveStatus.approved || isAwaitingDecision(r)) &&
                r.dateTo.compareTo(today) >= 0,
          )
          .toList()
        ..sort((a, b) => a.dateFrom.compareTo(b.dateFrom));
  return upcoming.isEmpty ? null : upcoming.first;
}

String leaveCountdown(LeaveRequest r, String today) {
  if (r.dateFrom.compareTo(today) <= 0) return 'идёт сейчас';
  final n = leaveDaysInclusive(today, r.dateFrom) - 1;
  if (n == 1) return 'завтра';
  return 'через $n дн.';
}

List<LeaveRequest> sortLeaveRequests(Iterable<LeaveRequest> items) {
  final list = items.toList()
    ..sort((a, b) {
      final ca = a.createdAt;
      final cb = b.createdAt;
      if (ca != null && cb != null && ca != cb) return cb.compareTo(ca);
      return b.id.compareTo(a.id);
    });
  return list;
}

bool leaveMatchesQuery(LeaveRequest r, String query) {
  final q = query.trim().toLowerCase().replaceAll('#', '');
  if (q.isEmpty) return true;
  final hay = [
    r.employeeName,
    r.employeeEmail,
    r.employeePosition,
    r.partnerName,
    '${r.id}',
  ].whereType<String>().join(' ').toLowerCase();
  return hay.contains(q);
}

class PersonAbsenceRun {
  const PersonAbsenceRun({
    required this.employeeId,
    required this.name,
    required this.kind,
    required this.kindCode,
    required this.from,
    required this.to,
  });

  final int employeeId;
  final String name;
  final String kind;
  final int kindCode;
  final String from;
  final String to;

  int get days => leaveDaysInclusive(from, to);
}

List<PersonAbsenceRun> absenceRunsInMonth(
  Iterable<AbsenceDay> days,
  int year,
  int month,
) {
  final byPerson = <int, List<AbsenceDay>>{};
  for (final d in days) {
    byPerson.putIfAbsent(d.employeeId, () => []).add(d);
  }
  final monthStart = vacationYmd(DateTime(year, month));
  final monthEnd = vacationYmd(DateTime(year, month + 1, 0));
  final out = <PersonAbsenceRun>[];
  for (final list in byPerson.values) {
    list.sort((a, b) => a.date.compareTo(b.date));
    PersonAbsenceRun? open;
    void flush() {
      final run = open;
      if (run != null &&
          run.to.compareTo(monthStart) >= 0 &&
          run.from.compareTo(monthEnd) <= 0) {
        out.add(run);
      }
      open = null;
    }

    for (final d in list) {
      final run = open;
      final key = absenceKeyOf(d.kind, d.kindCode);
      if (run != null &&
          absenceKeyOf(run.kind, run.kindCode) == key &&
          leaveDaysInclusive(run.to, d.date) == 2) {
        open = PersonAbsenceRun(
          employeeId: run.employeeId,
          name: run.name,
          kind: run.kind,
          kindCode: run.kindCode,
          from: run.from,
          to: d.date,
        );
      } else if (run != null && run.to == d.date) {
        continue;
      } else {
        flush();
        open = PersonAbsenceRun(
          employeeId: d.employeeId,
          name: d.name,
          kind: d.kind,
          kindCode: d.kindCode,
          from: d.date,
          to: d.date,
        );
      }
    }
    flush();
  }
  out.sort((a, b) {
    final c = a.from.compareTo(b.from);
    return c != 0 ? c : a.name.compareTo(b.name);
  });
  return out;
}
