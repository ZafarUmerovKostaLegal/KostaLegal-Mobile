import 'dart:math';

import 'package:intl/intl.dart';

import '../../../core/auth/org_roles.dart';
import '../../admin/domain/admin_logic.dart';
import '../../admin/domain/admin_models.dart';
import '../../contacts/domain/contacts_models.dart';
import 'entities/tt_projects.dart';

const registrationTask = 'My mehnat registration';
const registrationFee = 230000.0;
const registrationCurrency = 'UZS';
const billableProjectTasks = [
  'Court Hearing',
  'Court Hearing Preparation',
  'Document Review',
  'Document Submission',
  'Drafting',
  'Drafting Documents',
  'Emails',
  'Meetings',
  registrationTask,
  'Research',
  'Telephone calls',
];
const nonBillableProjectTasks = [
  'Kosta Legal Internal',
  'Accounting',
  'Business Development',
  'Lunch/Dinner',
  'Other research',
  'Proposals',
  'Publications',
  'Review new legislation',
];
const defaultProjectTasks = [
  ...billableProjectTasks,
  ...nonBillableProjectTasks,
];
const maxDueDays = 3650;

final _spaces = RegExp(r'\s+');
final _digits = RegExp(r'^\d+$');

String _key(String text) =>
    text.trim().toLowerCase().replaceAll('ё', 'е').replaceAll(_spaces, ' ');

int _byName(String a, String b) => _key(a).compareTo(_key(b));

String amountText(double? value) => value == null
    ? ''
    : value == value.roundToDouble() && value.abs() < 1e15
    ? value.toStringAsFixed(0)
    : '$value';

String? numberProblem(String raw, String field) =>
    raw.trim().isNotEmpty && parseAmount(raw) == null
    ? '$field: введите число'
    : null;

(double?, String?) parsePercent(String raw, String field) {
  if (raw.trim().isEmpty) return (null, null);
  final value = parseAmount(raw);
  return value == null || value < 0 || value > 100
      ? (null, '$field: введите число от 0 до 100')
      : (value, null);
}

(int?, String?) parseDueDays(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return (null, null);
  final value = _digits.hasMatch(text) ? int.tryParse(text) : null;
  return value == null || value > maxDueDays
      ? (null, 'Срок оплаты: введите целое число от 0 до $maxDueDays')
      : (value, null);
}

String clientTerms(ClientDraft client) => [
  client.currency,
  if (client.dueDays case final days?)
    days == 0 ? 'оплата в день счёта' : 'оплата за $days дн.',
  if ((client.tax ?? 0) > 0) 'налог ${formatNumber(client.tax!)}%',
  if ((client.secondTax ?? 0) > 0)
    'второй налог ${formatNumber(client.secondTax!)}%',
  if ((client.discount ?? 0) > 0) 'скидка ${formatNumber(client.discount!)}%',
].join(' · ');

List<ClientInfo> filterClients(
  List<ClientInfo> clients, {
  required bool archived,
  required String query,
}) {
  final words = _key(query).split(' ');
  return [
    for (final client in clients)
      if (client.archived == archived &&
          words.every(
            _key(
              [
                client.details.name,
                client.details.address,
                client.details.phone,
                client.details.email,
                client.details.contactName,
                client.details.contactPhone,
                client.details.contactEmail,
              ].join(' '),
            ).contains,
          ))
        client,
  ]..sort((a, b) => _byName(a.name, b.name));
}

ProjectState projectState(ProjectInfo project, DateTime now) {
  final end = project.end ?? '';
  if (project.archivedFlag ||
      (end.isNotEmpty && end.compareTo(toIsoDay(now.toUtc())) < 0)) {
    return ProjectState.archived;
  }
  return project.pausedFlag ? ProjectState.paused : ProjectState.active;
}

String projectTypeLabel(ProjectInfo project) {
  if (project.type != ProjectType.hourPackage) return project.type.label;
  final hours = project.packageHours ?? project.budgetHours;
  final fee = project.packageFee ?? project.budgetAmount;
  return hours == null || fee == null
      ? project.type.label
      : 'Пакет: ${formatNumber(hours)} ч в месяц '
            'за ${formatMoney(fee, project.currency)}';
}

String projectDates(ProjectInfo project) =>
    switch ((project.start, project.end)) {
      (null, null) => '',
      (final start?, null) => 'с ${formatDay(start)}',
      (null, final end?) => 'до ${formatDay(end)}',
      (final start?, final end?) => '${formatDay(start)} – ${formatDay(end)}',
    };

const noPartner = 0;

class ProjectFilter {
  const ProjectFilter({
    this.query = '',
    this.state = ProjectState.active,
    this.clientId,
    this.partnerId,
  });

  final String query;
  final ProjectState? state;
  final String? clientId;
  final int? partnerId;

  int get count => (clientId == null ? 0 : 1) + (partnerId == null ? 0 : 1);

  ProjectFilter withQuery(String query) => ProjectFilter(
    query: query,
    state: state,
    clientId: clientId,
    partnerId: partnerId,
  );

  ProjectFilter withState(ProjectState? state) => ProjectFilter(
    query: query,
    state: state,
    clientId: clientId,
    partnerId: partnerId,
  );
}

class ProjectGroup {
  const ProjectGroup({
    required this.clientId,
    required this.client,
    required this.projects,
  });

  final String clientId;
  final String client;
  final List<ProjectInfo> projects;
}

List<ProjectGroup> groupProjects(
  List<ProjectInfo> projects,
  Map<String, String> clients,
  ProjectFilter filter, {
  required Set<int> partners,
  required DateTime now,
}) {
  final words = _key(filter.query).split(' ');
  bool matchesPartner(ProjectInfo project) {
    final ids = {
      ...project.partnerIds,
      ...project.memberIds.intersection(partners),
    };
    return switch (filter.partnerId) {
      null => true,
      noPartner => ids.isEmpty,
      final id => ids.contains(id) || project.memberIds.contains(id),
    };
  }

  final groups = <String, List<ProjectInfo>>{};
  for (final project in projects) {
    final text = _key(
      '${clients[project.clientId] ?? ''} ${project.name} ${project.code}',
    );
    if ((filter.state == null || projectState(project, now) == filter.state) &&
        (filter.clientId == null || project.clientId == filter.clientId) &&
        matchesPartner(project) &&
        words.every(text.contains)) {
      (groups[project.clientId] ??= []).add(project);
    }
  }
  return [
    for (final MapEntry(:key, :value) in groups.entries)
      ProjectGroup(
        clientId: key,
        client: clients[key] ?? 'Клиент не найден',
        projects: value..sort((a, b) => _byName(a.name, b.name)),
      ),
  ]..sort((a, b) => _byName(a.client, b.client));
}

bool _positive(double? value) => value != null && value > 0;

ProjectForm formOfProject(ProjectInfo project) {
  final budget = _budgetKind(project);
  final fixed = project.type == ProjectType.fixedFee;
  final keepsAll = budget.soft && !fixed && project.budgetType.isNotEmpty;
  return ProjectForm(
    name: project.name,
    code: project.code,
    currency: project.currency,
    start: project.start,
    end: project.end,
    notes: project.notes,
    russianRecords: project.russianRecords,
    type: project.type,
    projectRateMode: project.projectRateMode,
    projectRate: project.projectRate,
    budget: budget,
    budgetAmount: budget.hasMoney || keepsAll
        ? fixed && !_positive(project.budgetAmount)
              ? project.fixedFee
              : project.budgetAmount
        : null,
    progressAmount: fixed || budget == ProjectBudgetKind.hours
        ? null
        : project.progressAmount,
    budgetHours: budget.hasHours || keepsAll ? project.budgetHours : null,
    packageHours: project.packageHours ?? project.budgetHours,
    packageFee: project.packageFee ?? project.budgetAmount ?? project.fixedFee,
    monthlyReset: project.monthlyReset,
    budgetWithExpenses: project.budgetWithExpenses,
    alerts: project.alerts,
    alertPercent: project.alertPercent ?? ProjectForm.defaultAlertPercent,
    skipPartnerConfirmation: project.skipPartnerConfirmation,
  );
}

ProjectBudgetKind _budgetKind(ProjectInfo project) {
  final hours = _positive(project.budgetHours);
  final money =
      _positive(project.budgetAmount) || _positive(project.progressAmount);
  if (project.type == ProjectType.fixedFee) {
    return _positive(project.budgetAmount) || project.fixedFee != null
        ? ProjectBudgetKind.money
        : ProjectBudgetKind.none;
  }
  final byAmounts = hours && money
      ? ProjectBudgetKind.both
      : hours
      ? ProjectBudgetKind.hours
      : money
      ? ProjectBudgetKind.money
      : ProjectBudgetKind.none;
  return switch (project.budgetType.toLowerCase().replaceAll('-', '_')) {
    'total_project_fees' || 'money' => ProjectBudgetKind.money,
    'total_project_hours' || 'hours' => ProjectBudgetKind.hours,
    'hourly_rate' || 'hourly' => ProjectBudgetKind.hourlyRate,
    'no_budget' || 'none' => ProjectBudgetKind.none,
    'hours_and_money' || 'hours_and_fees' || 'fees_and_hours' => byAmounts,
    _ =>
      !hours && !_positive(project.budgetAmount) && money
          ? ProjectBudgetKind.none
          : byAmounts,
  };
}

ProjectForm withProjectType(ProjectForm form, ProjectType type) =>
    form.copyWith(
      type: type,
      budget: type == ProjectType.fixedFee && !form.budget.hasMoney
          ? ProjectBudgetKind.money
          : form.budget,
    );

String? projectFormProblem(ProjectForm form) {
  if (form.name.trim().isEmpty) return 'Введите название проекта';
  final start = form.start;
  final end = form.end;
  if (start != null && end != null && end.compareTo(start) < 0) {
    return 'Дата окончания раньше даты начала';
  }
  final money = _positive(form.budgetAmount) || _positive(form.progressAmount);
  switch (form.type) {
    case ProjectType.fixedFee:
      if (!form.budget.hasMoney || !_positive(form.budgetAmount)) {
        return 'Укажите сумму фиксированного гонорара';
      }
    case ProjectType.hourPackage:
      if (!_positive(form.packageHours) || !_positive(form.packageFee)) {
        return 'Укажите часы пакета и его стоимость';
      }
    case ProjectType.hourly || ProjectType.nonBillable:
      if (form.budget == ProjectBudgetKind.money && !money) {
        return 'Укажите лимит или сумму для прогресса';
      }
    case ProjectType.noBudget:
      break;
  }
  if (form.type != ProjectType.hourPackage &&
      form.type != ProjectType.noBudget &&
      form.budget == ProjectBudgetKind.both) {
    if (!_positive(form.budgetHours)) return 'Укажите лимит часов';
    if (!money) return 'Укажите сумму бюджета';
  }
  if (form.type.usesRates &&
      form.projectRateMode &&
      !_positive(form.projectRate)) {
    return 'Укажите ставку проекта';
  }
  if (form.alerts &&
      form.type != ProjectType.noBudget &&
      form.alertPercent != null &&
      (form.alertPercent! <= 0 || form.alertPercent! > 100)) {
    return 'Порог предупреждения: от 1 до 100%';
  }
  return null;
}

enum RateSource { project, common, other }

class MemberRate {
  const MemberRate(this.rate, this.source);

  final UserRate rate;
  final RateSource source;
}

UserRate? _bestRate(Iterable<UserRate> rates, String currency, String today) {
  final all = rates.toList();
  if (all.isEmpty) return null;
  final current = [
    for (final rate in all)
      if (rateIsCurrent(rate, today)) rate,
  ];
  final pool = current.isEmpty ? all : current;
  final same = [
    for (final rate in pool)
      if (rate.currency.toUpperCase() == currency.toUpperCase()) rate,
  ];
  return (same.isEmpty ? pool : same).reduce((a, b) {
    final order = (a.from ?? '').compareTo(b.from ?? '');
    return order > 0 || (order == 0 && a.id.compareTo(b.id) >= 0) ? a : b;
  });
}

MemberRate? memberRate(
  List<UserRate> rates,
  String projectId,
  String currency,
  String today,
) {
  for (final (source, scope) in [
    (
      RateSource.project,
      rates.where((r) => projectId.isNotEmpty && r.projectId == projectId),
    ),
    (RateSource.common, rates.where((r) => r.projectId == null)),
    (
      RateSource.other,
      rates.where((r) => r.projectId != null && r.projectId != projectId),
    ),
  ]) {
    final rate = _bestRate(scope, currency, today);
    if (rate != null) return MemberRate(rate, source);
  }
  return null;
}

bool hasCurrentRate(List<UserRate> rates, String currency, String today) =>
    rates.any(
      (rate) =>
          rate.currency.toUpperCase() == currency.toUpperCase() &&
          rateIsCurrent(rate, today),
    );

bool isPartnerPosition(String position) {
  final key = normalizeOrgRoleKey(position);
  return key.contains('партнер') || key.contains('partner');
}

List<Colleague> projectCandidates(List<Colleague> people, Set<int> taken) => [
  for (final person in people)
    if (!taken.contains(person.id) &&
        !const {
          'admin',
          'info',
        }.contains(_key(person.email).split('@').first) &&
        _key(person.name) != 'главный администратор')
      person,
]..sort((a, b) => _byName(a.name, b.name));

List<Colleague> searchCandidates(List<Colleague> people, String query) {
  final words = _key(query).split(' ');
  return [
    for (final person in people)
      if (words.every(
        _key('${person.name} ${person.email} ${person.position}').contains,
      ))
        person,
  ];
}

const _latin = {
  'А': 'A',
  'Б': 'B',
  'В': 'V',
  'Г': 'G',
  'Д': 'D',
  'Е': 'E',
  'Ё': 'E',
  'Ж': 'Z',
  'З': 'Z',
  'И': 'I',
  'Й': 'J',
  'К': 'K',
  'Л': 'L',
  'М': 'M',
  'Н': 'N',
  'О': 'O',
  'П': 'P',
  'Р': 'R',
  'С': 'S',
  'Т': 'T',
  'У': 'U',
  'Ф': 'F',
  'Х': 'H',
  'Ц': 'C',
  'Ч': 'C',
  'Ш': 'S',
  'Щ': 'S',
  'Ъ': 'E',
  'Ы': 'Y',
  'Э': 'E',
  'Ю': 'U',
  'Я': 'A',
};
final _codeSplit = RegExp(r'[\s/\\._\-–—]+');
final _codeChar = RegExp('[A-Z0-9]');
final _vowels = RegExp('[AEIOU]');
final _codeFormat = RegExp(r'^KL-([A-Z0-9]{4})-(\d{2})/(\d{2})$');

String _toLatin(String text) => [
  for (final char in text.toUpperCase().split(''))
    if (_codeChar.hasMatch(char)) char else _latin[char] ?? '',
].join();

String _take(String text, int count) =>
    text.substring(0, min(text.length, count));

String _shorten(String word, int count) =>
    _take(word.replaceAll(_vowels, '') + word, count);

String projectCodeToken(String name) {
  final words = [
    for (final word in name.split(_codeSplit))
      if (_toLatin(word) case final latin when latin.isNotEmpty) latin,
  ];
  if (words.isEmpty) return 'XXXX';
  final token = words.length == 1
      ? _shorten(words.first, 4)
      : _shorten(words[0], 2) +
            _shorten(words[1], 2) +
            _shorten(words.join(), 4);
  return _take(token.padRight(4, 'X'), 4);
}

String suggestProjectCode({
  required String name,
  required ClientInfo client,
  required List<ClientInfo> clients,
  required List<ProjectInfo> projects,
}) {
  final token = name.trim().isEmpty
      ? _take(_toLatin(client.name).padRight(4, 'X'), 4)
      : projectCodeToken(name);
  final ordered = [...clients]
    ..sort((a, b) {
      final order = a.createdAt.compareTo(b.createdAt);
      return order != 0 ? order : a.id.compareTo(b.id);
    });
  final place = (ordered.indexWhere((c) => c.id == client.id) + 1).clamp(1, 99);
  final codes = [
    for (final project in projects)
      if (project.clientId == client.id && project.code.trim().isNotEmpty)
        project.code.trim().toUpperCase(),
  ];
  var last = codes.length;
  for (final code in codes) {
    final match = _codeFormat.firstMatch(code);
    if (match != null && match[1] == token && int.parse(match[2]!) == place) {
      last = max(last, int.parse(match[3]!));
    }
  }
  return 'KL-$token-${'$place'.padLeft(2, '0')}/'
      '${'${min(last + 1, 99)}'.padLeft(2, '0')}';
}

class HoursBar {
  const HoursBar({
    required this.label,
    required this.billable,
    required this.nonBillable,
  });

  final String label;
  final double billable;
  final double nonBillable;

  double get hours => billable + nonBillable;
}

const _maxBars = 18;

List<HoursBar> projectHoursBars(List<ProjectWeek> weeks) {
  final first = weeks.indexWhere((week) => week.hours > 0);
  if (first < 0) return const [];
  final last = weeks.lastIndexWhere((week) => week.hours > 0);
  final used = weeks.sublist(first, last + 1);
  if (used.length <= _maxBars) {
    return [
      for (final week in used)
        HoursBar(
          label: DateFormat('d MMM', 'ru').format(week.start),
          billable: week.billable,
          nonBillable: week.nonBillable,
        ),
    ];
  }
  final months = _grouped(used, (day) => DateTime(day.year, day.month));
  return months.length <= _maxBars
      ? _bars(months, DateFormat('LLL yy', 'ru'))
      : _bars(_grouped(used, (day) => DateTime(day.year)), DateFormat('yyyy'));
}

Map<DateTime, (double, double)> _grouped(
  List<ProjectWeek> weeks,
  DateTime Function(DateTime day) key,
) {
  final result = <DateTime, (double, double)>{};
  for (final week in weeks) {
    final (billable, other) = result[key(week.start)] ?? (0.0, 0.0);
    result[key(week.start)] = (
      billable + week.billable,
      other + week.nonBillable,
    );
  }
  return result;
}

List<HoursBar> _bars(
  Map<DateTime, (double, double)> groups,
  DateFormat format,
) => [
  for (final MapEntry(:key, :value) in groups.entries)
    HoursBar(
      label: format.format(key),
      billable: value.$1,
      nonBillable: value.$2,
    ),
];
