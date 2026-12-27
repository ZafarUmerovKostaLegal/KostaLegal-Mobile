import '../../../admin/domain/admin_logic.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/tt_projects_logic.dart';

typedef Json = Map<String, dynamic>;

Object? _pick(Json row, String snake, String camel) => row[snake] ?? row[camel];

String _text(Object? value) => value == null ? '' : '$value'.trim();

String? _day(Object? value) {
  final text = _text(value);
  return text.length < 10 ? null : text.substring(0, 10);
}

double? _number(Object? value) => switch (value) {
  final num number => number.toDouble(),
  final String text => parseAmount(text),
  _ => null,
};

double _amount(Object? value) => _number(value) ?? 0;

Set<int> _ids(Object? value) => {
  if (value is List)
    for (final item in value)
      if (_number(item)?.toInt() case final id? when id > 0) id,
};

Json _map(Object? raw) => raw is Map ? Map<String, dynamic>.from(raw) : {};

List<Json> projectRows(Object? raw) {
  final list = raw is Map ? raw['items'] ?? raw['data'] ?? raw['results'] : raw;
  return [
    if (list is List)
      for (final row in list)
        if (row is Map) Map<String, dynamic>.from(row),
  ];
}

ClientContact? _contact(Json row) {
  final id = _text(row['id']);
  return id.isEmpty
      ? null
      : ClientContact(
          id: id,
          name: _text(row['name']),
          phone: _text(row['phone']),
          email: _text(row['email']),
        );
}

List<ClientContact> parseContacts(Object? raw) => [
  for (final row in projectRows(raw)) ?_contact(row),
];

ClientInfo? parseClient(Object? raw) {
  final row = _map(raw);
  final id = _text(row['id']);
  if (id.isEmpty) return null;
  final integration = _text(row['integration']);
  final currency = _text(row['currency']).toUpperCase();
  return ClientInfo(
    id: id,
    archived: _pick(row, 'is_archived', 'isArchived') == true,
    createdAt: _text(_pick(row, 'created_at', 'createdAt')),
    contacts: parseContacts(_pick(row, 'extra_contacts', 'extraContacts')),
    details: ClientDraft(
      name: _text(row['name']),
      address: _text(row['address']),
      currency: currency.isEmpty ? 'USD' : currency,
      dueDays: _number(
        _pick(row, 'invoice_due_days_after_issue', 'invoiceDueDaysAfterIssue'),
      )?.toInt(),
      tax: _number(_pick(row, 'tax_percent', 'taxPercent')),
      secondTax: _number(_pick(row, 'tax2_percent', 'tax2Percent')),
      discount: _number(_pick(row, 'discount_percent', 'discountPercent')),
      phone: _text(row['phone']),
      email: _text(row['email']),
      contactName: _text(_pick(row, 'contact_name', 'contactName')),
      contactPhone: _text(_pick(row, 'contact_phone', 'contactPhone')),
      contactEmail: _text(_pick(row, 'contact_email', 'contactEmail')),
      integration: integration.isEmpty ? null : integration,
    ),
  );
}

List<ClientInfo> parseClients(Object? raw) => [
  for (final row in projectRows(raw)) ?parseClient(row),
];

String? _orNull(String text) => text.trim().isEmpty ? null : text.trim();

String? _decimal(double? value) => value == null ? null : amountText(value);

Json clientBody(ClientDraft draft) => {
  'name': draft.name.trim(),
  'address': _orNull(draft.address),
  'currency': draft.currency,
  'invoiceDueMode': 'custom',
  'invoiceDueDaysAfterIssue': draft.dueDays,
  'taxPercent': draft.tax,
  'tax2Percent': draft.secondTax,
  'discountPercent': draft.discount,
  'phone': _orNull(draft.phone),
  'email': _orNull(draft.email),
  'contactName': _orNull(draft.contactName),
  'contactPhone': _orNull(draft.contactPhone),
  'contactEmail': _orNull(draft.contactEmail),
  'integration': draft.integration,
};

ProjectInfo? parseProject(Object? raw) {
  final row = _map(raw);
  final id = _text(row['id']);
  final clientId = _text(_pick(row, 'client_id', 'clientId'));
  if (id.isEmpty || clientId.isEmpty) return null;
  double? number(String snake, String camel) =>
      _number(_pick(row, snake, camel));
  bool flag(String snake, String camel) => _pick(row, snake, camel) == true;
  final currency = _text(row['currency']).toUpperCase();
  final type = _text(_pick(row, 'project_type', 'projectType'));
  final status = _text(row['status']).toLowerCase();
  return ProjectInfo(
    id: id,
    clientId: clientId,
    name: _text(row['name']),
    code: _text(row['code']),
    currency: currency.isEmpty ? 'USD' : currency,
    start: _day(_pick(row, 'start_date', 'startDate')),
    end: _day(_pick(row, 'end_date', 'endDate')),
    notes: _text(row['notes']),
    visibility:
        _orNull(_text(_pick(row, 'report_visibility', 'reportVisibility'))) ??
        'managers_only',
    russianRecords:
        _text(
          _pick(row, 'records_language', 'recordsLanguage'),
        ).toUpperCase() ==
        'RU',
    type: ProjectType.values.firstWhere(
      (value) => value.apiValue == type,
      orElse: () => ProjectType.hourly,
    ),
    projectRateMode:
        _text(_pick(row, 'billable_rate_type', 'billableRateType')) ==
        'project_billable_rate',
    projectRate: number(
      'project_billable_rate_amount',
      'projectBillableRateAmount',
    ),
    budgetType: _text(_pick(row, 'budget_type', 'budgetType')),
    budgetAmount: number('budget_amount', 'budgetAmount'),
    progressAmount: number('progress_budget_amount', 'progressBudgetAmount'),
    budgetHours: number('budget_hours', 'budgetHours'),
    fixedFee: number('fixed_fee_amount', 'fixedFeeAmount'),
    packageHours: number('package_hours_per_month', 'packageHoursPerMonth'),
    packageFee: number('package_fee_amount', 'packageFeeAmount'),
    monthlyReset: flag('budget_resets_every_month', 'budgetResetsEveryMonth'),
    budgetWithExpenses: flag(
      'budget_includes_expenses',
      'budgetIncludesExpenses',
    ),
    alerts: flag('send_budget_alerts', 'sendBudgetAlerts'),
    alertPercent: number(
      'budget_alert_threshold_percent',
      'budgetAlertThresholdPercent',
    ),
    skipPartnerConfirmation: flag(
      'skip_partner_invoice_confirmation',
      'skipPartnerInvoiceConfirmation',
    ),
    deletable: row['deletable'] == true,
    archivedFlag: flag('is_archived', 'isArchived') || status == 'archived',
    pausedFlag: flag('is_paused', 'isPaused') || status == 'paused',
    partnerIds: _ids(_pick(row, 'partner_auth_user_ids', 'partnerAuthUserIds')),
    memberIds: _ids(
      _pick(row, 'participant_auth_user_ids', 'participantAuthUserIds'),
    ),
  );
}

List<ProjectInfo> parseProjectList(Object? raw) => [
  for (final row in projectRows(raw)) ?parseProject(row),
];

Json projectBody(ProjectForm form) {
  final type = form.type;
  final budget = form.budget;
  final package = type == ProjectType.hourPackage;
  final noBudget = type == ProjectType.noBudget;
  final plain = !package && !noBudget;
  final amount = package
      ? form.packageFee
      : plain && budget.hasMoney
      ? form.budgetAmount
      : null;
  final hours = package
      ? form.packageHours
      : plain && budget.hasHours
      ? form.budgetHours
      : null;
  final progress =
      plain && type != ProjectType.fixedFee && budget != ProjectBudgetKind.hours
      ? form.progressAmount
      : null;
  return {
    'name': form.name.trim(),
    'code': _orNull(form.code),
    'currency': form.currency,
    'startDate': form.start,
    'endDate': form.end,
    'notes': _orNull(form.notes),
    'reportVisibility': 'managers_only',
    'recordsLanguage': form.russianRecords ? 'RU' : 'ENG',
    'projectType': type.apiValue,
    'billableRateType': !type.usesRates
        ? null
        : form.projectRateMode
        ? 'project_billable_rate'
        : 'person_billable_rate',
    'projectBillableRateAmount': type.usesRates && form.projectRateMode
        ? _decimal(form.projectRate)
        : null,
    if (noBudget)
      'budgetType': ProjectBudgetKind.none.apiValue
    else if (budget.soft)
      'budgetType': budget.apiValue,
    'budgetAmount': _decimal(amount),
    'progressBudgetAmount': _decimal(progress),
    'budgetHours': _decimal(hours),
    if (package) ...{
      'packageHoursPerMonth': _decimal(form.packageHours),
      'packageFeeAmount': _decimal(form.packageFee),
    },
    'budgetResetsEveryMonth': !noBudget && form.monthlyReset,
    'budgetIncludesExpenses': !noBudget && form.budgetWithExpenses,
    'sendBudgetAlerts': !noBudget && form.alerts,
    'budgetAlertThresholdPercent': !noBudget && form.alerts
        ? _decimal(form.alertPercent ?? ProjectForm.defaultAlertPercent)
        : null,
    'skipPartnerInvoiceConfirmation': form.skipPartnerConfirmation,
  };
}

Json duplicateBody(ProjectInfo project, List<int> memberIds) {
  final amount =
      project.budgetAmount ??
      (project.type == ProjectType.fixedFee ? project.fixedFee : null);
  return {
    'name': '${project.name} (копия)',
    'code': null,
    'currency': project.currency,
    'startDate': project.start,
    'endDate': null,
    'notes': _orNull(project.notes),
    'reportVisibility': project.visibility,
    'recordsLanguage': project.russianRecords ? 'RU' : 'ENG',
    'projectType': project.type.apiValue,
    'billableRateType': !project.type.usesRates
        ? null
        : project.projectRateMode
        ? 'project_billable_rate'
        : 'person_billable_rate',
    'projectBillableRateAmount': _decimal(project.projectRate),
    'budgetAmount': _decimal(amount),
    'progressBudgetAmount': _decimal(project.progressAmount),
    'budgetHours': _decimal(project.budgetHours),
    'budgetResetsEveryMonth': project.monthlyReset,
    'budgetIncludesExpenses': project.budgetWithExpenses,
    'sendBudgetAlerts': project.alerts,
    'budgetAlertThresholdPercent': _decimal(project.alertPercent),
    if (project.type == ProjectType.hourPackage) ...{
      'packageHoursPerMonth': _decimal(
        project.packageHours ?? project.budgetHours,
      ),
      'packageFeeAmount': _decimal(project.packageFee ?? amount),
    },
    if (project.projectRateMode && memberIds.isNotEmpty)
      'initialTimeTrackingUserAuthIds': memberIds,
  };
}

Map<String, ProjectBudgetUse> parseBudgets(Object? raw) => {
  for (final MapEntry(:key, :value) in _map(raw).entries)
    if (value is Map)
      if (_map(value) case final row)
        key: ProjectBudgetUse(
          limit: _number(
            _pick(row, 'budget_display_value', 'budgetDisplayValue'),
          ),
          spent: _number(_pick(row, 'budget_spent_value', 'budgetSpentValue')),
          remaining: _number(
            _pick(row, 'budget_remaining_value', 'budgetRemainingValue'),
          ),
          percent: _number(
            _pick(row, 'budget_progress_percent', 'budgetProgressPercent'),
          ),
          hours: _amount(_pick(row, 'logged_hours_value', 'loggedHoursValue')),
          configured:
              _pick(row, 'has_budget_configured', 'hasBudgetConfigured') ==
              true,
        ),
};

List<ProjectMember> parseMembers(Object? raw) => [
  for (final row in projectRows(raw))
    if (_number(_pick(row, 'auth_user_id', 'authUserId'))?.toInt()
        case final id?)
      ProjectMember(
        id: id,
        name:
            _orNull(_text(_pick(row, 'display_name', 'displayName'))) ??
            _orNull(_text(row['email'])) ??
            'ID $id',
        position: _text(row['position']),
        active:
            _pick(row, 'is_archived', 'isArchived') != true &&
            _pick(row, 'is_blocked', 'isBlocked') != true,
      ),
];

List<BudgetSlice> _budget(Json row, String currency) {
  final by = _text(
    _pick(row, 'budget_by', 'budgetBy'),
  ).toLowerCase().replaceAll('-', '_');
  if (_pick(row, 'has_budget', 'hasBudget') != true ||
      by.isEmpty ||
      by == 'none') {
    return const [];
  }
  final money = _orNull(_text(row['currency'])) ?? currency;
  BudgetSlice slice(Json part, String? currency) => BudgetSlice(
    limit: _amount(part['budget'] ?? part['limit']),
    spent: _amount(part['spent']),
    currency: currency,
  );
  Json? part(String snake, String camel, String short) {
    for (final value in [row[camel], row[snake], row[short]]) {
      if (value is Map) return _map(value);
    }
    return null;
  }

  if (by != 'hours_and_money' && by != 'hoursandmoney') {
    return [slice(row, by == 'hours' ? null : money)];
  }
  return [
    if (part('budget_money', 'budgetMoney', 'money') case final value?)
      slice(value, money),
    if (part('hours_budget', 'hoursBudget', 'hours') ??
            part('budget_hours', 'budgetHours', 'hours')
        case final value?)
      slice(value, null),
  ];
}

ProjectDashboard parseDashboard(Object? raw) {
  final json = _map(raw);
  final totals = _map(json['totals']);
  double total(String snake, String camel) =>
      _amount(_pick(totals, snake, camel));
  final currency = _text(json['currency']).toUpperCase();
  return ProjectDashboard(
    currency: currency,
    hours: total('total_hours', 'totalHours'),
    billableHours: total('billable_hours', 'billableHours'),
    nonBillableHours: total('non_billable_hours', 'nonBillableHours'),
    amount: total('billable_amount', 'billableAmount'),
    cost: total('internal_cost_amount', 'internalCostAmount'),
    costComplete:
        _pick(totals, 'internal_costs_complete', 'internalCostsComplete') !=
        false,
    unbilled: total('unbilled_amount', 'unbilledAmount'),
    expenses: total('expense_equivalent_total', 'expenseEquivalentTotal'),
    expensesUzs: total('expense_amount_uzs', 'expenseAmountUzs'),
    expenseCount: total('expense_count', 'expenseCount').round(),
    budget: _budget(_map(json['budget']), currency),
    weeks: [
      for (final row in projectRows(
        _pick(json, 'hours_by_week', 'hoursByWeek'),
      ))
        if (DateTime.tryParse(_text(_pick(row, 'week_start', 'weekStart')))
            case final start?)
          _week(row, start),
    ]..sort((a, b) => a.start.compareTo(b.start)),
    tasks: [
      for (final row in projectRows(json['tasks']))
        ProjectTaskUse(
          id: _text(_pick(row, 'task_id', 'taskId')),
          name: _orNull(_text(row['name'])) ?? 'Без задачи',
          billable: row['billable'] != false,
          hours: _amount(row['hours']),
          amount: _amount(_pick(row, 'billable_amount', 'billableAmount')),
          workers: _workers(row['members'] ?? row['team'] ?? row['users']),
        ),
    ]..sort((a, b) => b.hours.compareTo(a.hours)),
    team: _workers(
      json['team'] ??
          json['team_members'] ??
          json['members'] ??
          json['project_team'],
    ),
    invoices: [
      for (final row in projectRows(json['invoices']))
        ProjectInvoice(
          id: _text(row['id']),
          amount: _amount(row['amount']),
          currency: _orNull(_text(row['currency'])) ?? 'USD',
          issued: _day(_pick(row, 'issued_at', 'issuedAt')),
          status: _text(row['status']).toLowerCase(),
        ),
    ],
  );
}

ProjectWeek _week(Json row, DateTime start) {
  final hours = _amount(row['hours']);
  final other = _amount(_pick(row, 'non_billable_hours', 'nonBillableHours'));
  final billable = _number(_pick(row, 'billable_hours', 'billableHours'));
  return ProjectWeek(
    start: DateTime(start.year, start.month, start.day),
    billable: billable ?? hours - other,
    nonBillable: other,
  );
}

List<ProjectWorker> _workers(Object? raw) => [
  for (final row in projectRows(raw))
    ProjectWorker(
      name: _orNull(_text(row['name'])) ?? 'Без имени',
      hours: _amount(row['hours']),
      billableHours: _amount(_pick(row, 'billable_hours', 'billableHours')),
      amount: _amount(_pick(row, 'billable_amount', 'billableAmount')),
      cost: _amount(_pick(row, 'internal_cost_amount', 'internalCostAmount')),
    ),
]..sort((a, b) => b.hours.compareTo(a.hours));

String projectProblemText(String message) {
  for (final (part, text) in const [
    (
      'project with this code already exists',
      'У клиента уже есть проект с таким кодом',
    ),
    (
      'has time entries',
      'В проекте уже есть записи времени: удалить его нельзя, '
          'отправьте в архив',
    ),
    ('Client not found', 'Клиент не найден: возможно, его уже удалили'),
    ('Project not found', 'Проект не найден: возможно, его уже удалили'),
    ('Contact not found', 'Контакт не найден: возможно, его уже удалили'),
    ('end_date must be on or after', 'Дата окончания раньше даты начала'),
  ]) {
    if (message.toLowerCase().contains(part.toLowerCase())) return text;
  }
  return projectAccessError(message);
}
