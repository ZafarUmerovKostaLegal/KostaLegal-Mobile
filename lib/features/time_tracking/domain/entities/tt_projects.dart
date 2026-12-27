import 'package:equatable/equatable.dart';

class ClientContact extends Equatable {
  const ClientContact({
    this.id = '',
    required this.name,
    this.phone = '',
    this.email = '',
  });

  final String id;
  final String name;
  final String phone;
  final String email;

  @override
  List<Object?> get props => [id, name, phone, email];
}

class ClientDraft extends Equatable {
  const ClientDraft({
    required this.name,
    this.address = '',
    this.currency = 'USD',
    this.dueDays = defaultDueDays,
    this.tax,
    this.secondTax,
    this.discount,
    this.phone = '',
    this.email = '',
    this.contactName = '',
    this.contactPhone = '',
    this.contactEmail = '',
    this.integration,
  });

  static const defaultDueDays = 15;

  final String name;
  final String address;
  final String currency;
  final int? dueDays;
  final double? tax;
  final double? secondTax;
  final double? discount;
  final String phone;
  final String email;
  final String contactName;
  final String contactPhone;
  final String contactEmail;
  final String? integration;

  @override
  List<Object?> get props => [
    name,
    address,
    currency,
    dueDays,
    tax,
    secondTax,
    discount,
    phone,
    email,
    contactName,
    contactPhone,
    contactEmail,
    integration,
  ];
}

class ClientInfo extends Equatable {
  const ClientInfo({
    required this.id,
    required this.details,
    this.archived = false,
    this.contacts = const [],
    this.createdAt = '',
  });

  final String id;
  final ClientDraft details;
  final bool archived;
  final List<ClientContact> contacts;
  final String createdAt;

  String get name => details.name;

  @override
  List<Object?> get props => [id, details, archived, contacts, createdAt];
}

enum ProjectType {
  hourly('time_and_materials', 'Предельное вознаграждение'),
  fixedFee('fixed_fee', 'Фиксированный гонорар'),
  nonBillable('non_billable', 'Не оплачиваемый'),
  hourPackage('hour_package', 'Пакет часов'),
  noBudget('no_budget', 'Без бюджета');

  const ProjectType(this.apiValue, this.label);

  final String apiValue;
  final String label;

  bool get usesRates => this != nonBillable;
}

enum ProjectBudgetKind {
  hourlyRate('hourly_rate', 'Почасовая ставка'),
  none('no_budget', 'Без бюджета'),
  money('total_project_fees', 'Только деньги'),
  hours('total_project_hours', 'Только часы'),
  both('fees_and_hours', 'Сумма и часы');

  const ProjectBudgetKind(this.apiValue, this.label);

  final String apiValue;
  final String label;

  bool get soft => this == hourlyRate || this == none;
  bool get hasMoney => this == money || this == both;
  bool get hasHours => this == hours || this == both;
}

enum ProjectState {
  active('Активные', 'Активен'),
  paused('На паузе', 'На паузе'),
  archived('Архив', 'В архиве');

  const ProjectState(this.group, this.label);

  final String group;
  final String label;
}

class ProjectInfo extends Equatable {
  const ProjectInfo({
    required this.id,
    required this.clientId,
    required this.name,
    this.code = '',
    this.currency = 'USD',
    this.start,
    this.end,
    this.notes = '',
    this.visibility = 'managers_only',
    this.russianRecords = false,
    this.type = ProjectType.hourly,
    this.projectRateMode = false,
    this.projectRate,
    this.budgetType = '',
    this.budgetAmount,
    this.progressAmount,
    this.budgetHours,
    this.fixedFee,
    this.packageHours,
    this.packageFee,
    this.monthlyReset = false,
    this.budgetWithExpenses = false,
    this.alerts = false,
    this.alertPercent,
    this.skipPartnerConfirmation = false,
    this.deletable = false,
    this.archivedFlag = false,
    this.pausedFlag = false,
    this.partnerIds = const {},
    this.memberIds = const {},
  });

  final String id;
  final String clientId;
  final String name;
  final String code;
  final String currency;
  final String? start;
  final String? end;
  final String notes;
  final String visibility;
  final bool russianRecords;
  final ProjectType type;
  final bool projectRateMode;
  final double? projectRate;
  final String budgetType;
  final double? budgetAmount;
  final double? progressAmount;
  final double? budgetHours;
  final double? fixedFee;
  final double? packageHours;
  final double? packageFee;
  final bool monthlyReset;
  final bool budgetWithExpenses;
  final bool alerts;
  final double? alertPercent;
  final bool skipPartnerConfirmation;
  final bool deletable;
  final bool archivedFlag;
  final bool pausedFlag;
  final Set<int> partnerIds;
  final Set<int> memberIds;

  @override
  List<Object?> get props => [
    id,
    clientId,
    name,
    code,
    currency,
    start,
    end,
    notes,
    visibility,
    russianRecords,
    type,
    projectRateMode,
    projectRate,
    budgetType,
    budgetAmount,
    progressAmount,
    budgetHours,
    fixedFee,
    packageHours,
    packageFee,
    monthlyReset,
    budgetWithExpenses,
    alerts,
    alertPercent,
    skipPartnerConfirmation,
    deletable,
    archivedFlag,
    pausedFlag,
    partnerIds,
    memberIds,
  ];
}

class ProjectForm extends Equatable {
  const ProjectForm({
    this.name = '',
    this.code = '',
    this.currency = 'USD',
    this.start,
    this.end,
    this.notes = '',
    this.russianRecords = false,
    this.type = ProjectType.hourly,
    this.projectRateMode = false,
    this.projectRate,
    this.budget = ProjectBudgetKind.hourlyRate,
    this.budgetAmount,
    this.progressAmount,
    this.budgetHours,
    this.packageHours,
    this.packageFee,
    this.monthlyReset = false,
    this.budgetWithExpenses = false,
    this.alerts = false,
    this.alertPercent = defaultAlertPercent,
    this.skipPartnerConfirmation = false,
  });

  static const defaultAlertPercent = 70.0;

  final String name;
  final String code;
  final String currency;
  final String? start;
  final String? end;
  final String notes;
  final bool russianRecords;
  final ProjectType type;
  final bool projectRateMode;
  final double? projectRate;
  final ProjectBudgetKind budget;
  final double? budgetAmount;
  final double? progressAmount;
  final double? budgetHours;
  final double? packageHours;
  final double? packageFee;
  final bool monthlyReset;
  final bool budgetWithExpenses;
  final bool alerts;
  final double? alertPercent;
  final bool skipPartnerConfirmation;

  bool get personalRates => type.usesRates && !projectRateMode;

  ProjectForm copyWith({
    String? name,
    String? code,
    String? currency,
    String? Function()? start,
    String? Function()? end,
    String? notes,
    bool? russianRecords,
    ProjectType? type,
    bool? projectRateMode,
    double? Function()? projectRate,
    ProjectBudgetKind? budget,
    double? Function()? budgetAmount,
    double? Function()? progressAmount,
    double? Function()? budgetHours,
    double? Function()? packageHours,
    double? Function()? packageFee,
    bool? monthlyReset,
    bool? budgetWithExpenses,
    bool? alerts,
    double? Function()? alertPercent,
    bool? skipPartnerConfirmation,
  }) => ProjectForm(
    name: name ?? this.name,
    code: code ?? this.code,
    currency: currency ?? this.currency,
    start: start == null ? this.start : start(),
    end: end == null ? this.end : end(),
    notes: notes ?? this.notes,
    russianRecords: russianRecords ?? this.russianRecords,
    type: type ?? this.type,
    projectRateMode: projectRateMode ?? this.projectRateMode,
    projectRate: projectRate == null ? this.projectRate : projectRate(),
    budget: budget ?? this.budget,
    budgetAmount: budgetAmount == null ? this.budgetAmount : budgetAmount(),
    progressAmount: progressAmount == null
        ? this.progressAmount
        : progressAmount(),
    budgetHours: budgetHours == null ? this.budgetHours : budgetHours(),
    packageHours: packageHours == null ? this.packageHours : packageHours(),
    packageFee: packageFee == null ? this.packageFee : packageFee(),
    monthlyReset: monthlyReset ?? this.monthlyReset,
    budgetWithExpenses: budgetWithExpenses ?? this.budgetWithExpenses,
    alerts: alerts ?? this.alerts,
    alertPercent: alertPercent == null ? this.alertPercent : alertPercent(),
    skipPartnerConfirmation:
        skipPartnerConfirmation ?? this.skipPartnerConfirmation,
  );

  @override
  List<Object?> get props => [
    name,
    code,
    currency,
    start,
    end,
    notes,
    russianRecords,
    type,
    projectRateMode,
    projectRate,
    budget,
    budgetAmount,
    progressAmount,
    budgetHours,
    packageHours,
    packageFee,
    monthlyReset,
    budgetWithExpenses,
    alerts,
    alertPercent,
    skipPartnerConfirmation,
  ];
}

class ProjectBudgetUse extends Equatable {
  const ProjectBudgetUse({
    this.limit,
    this.spent,
    this.remaining,
    this.percent,
    this.hours = 0,
    this.configured = false,
  });

  final double? limit;
  final double? spent;
  final double? remaining;
  final double? percent;
  final double hours;
  final bool configured;

  @override
  List<Object?> get props => [
    limit,
    spent,
    remaining,
    percent,
    hours,
    configured,
  ];
}

class ProjectMember extends Equatable {
  const ProjectMember({
    required this.id,
    required this.name,
    this.position = '',
    this.active = true,
  });

  final int id;
  final String name;
  final String position;
  final bool active;

  @override
  List<Object?> get props => [id, name, position, active];
}

class NewProjectMember extends Equatable {
  const NewProjectMember(this.id, [this.rate]);

  final int id;
  final double? rate;

  @override
  List<Object?> get props => [id, rate];
}

class BudgetSlice extends Equatable {
  const BudgetSlice({required this.limit, required this.spent, this.currency});

  final double limit;
  final double spent;
  final String? currency;

  bool get isHours => currency == null;
  double get remaining => limit - spent;
  double get percent => limit > 0 ? spent / limit * 100 : 0;

  @override
  List<Object?> get props => [limit, spent, currency];
}

class ProjectWeek extends Equatable {
  const ProjectWeek({
    required this.start,
    required this.billable,
    required this.nonBillable,
  });

  final DateTime start;
  final double billable;
  final double nonBillable;

  double get hours => billable + nonBillable;

  @override
  List<Object?> get props => [start, billable, nonBillable];
}

class ProjectWorker extends Equatable {
  const ProjectWorker({
    required this.name,
    required this.hours,
    this.billableHours = 0,
    this.amount = 0,
    this.cost = 0,
  });

  final String name;
  final double hours;
  final double billableHours;
  final double amount;
  final double cost;

  @override
  List<Object?> get props => [name, hours, billableHours, amount, cost];
}

class ProjectTaskUse extends Equatable {
  const ProjectTaskUse({
    required this.id,
    required this.name,
    required this.billable,
    required this.hours,
    required this.amount,
    this.workers = const [],
  });

  final String id;
  final String name;
  final bool billable;
  final double hours;
  final double amount;
  final List<ProjectWorker> workers;

  @override
  List<Object?> get props => [id, name, billable, hours, amount, workers];
}

class ProjectInvoice extends Equatable {
  const ProjectInvoice({
    required this.id,
    required this.amount,
    required this.currency,
    this.issued,
    this.status = '',
  });

  final String id;
  final double amount;
  final String currency;
  final String? issued;
  final String status;

  @override
  List<Object?> get props => [id, amount, currency, issued, status];
}

class ProjectDashboard extends Equatable {
  const ProjectDashboard({
    this.currency = '',
    this.hours = 0,
    this.billableHours = 0,
    this.nonBillableHours = 0,
    this.amount = 0,
    this.cost = 0,
    this.costComplete = true,
    this.unbilled = 0,
    this.expenses = 0,
    this.expensesUzs = 0,
    this.expenseCount = 0,
    this.budget = const [],
    this.weeks = const [],
    this.tasks = const [],
    this.team = const [],
    this.invoices = const [],
  });

  final String currency;
  final double hours;
  final double billableHours;
  final double nonBillableHours;
  final double amount;
  final double cost;
  final bool costComplete;
  final double unbilled;
  final double expenses;
  final double expensesUzs;
  final int expenseCount;
  final List<BudgetSlice> budget;
  final List<ProjectWeek> weeks;
  final List<ProjectTaskUse> tasks;
  final List<ProjectWorker> team;
  final List<ProjectInvoice> invoices;

  @override
  List<Object?> get props => [
    currency,
    hours,
    billableHours,
    nonBillableHours,
    amount,
    cost,
    costComplete,
    unbilled,
    expenses,
    expensesUzs,
    expenseCount,
    budget,
    weeks,
    tasks,
    team,
    invoices,
  ];
}
