import 'package:equatable/equatable.dart';

import 'tt_report_entry.dart';

enum TtReportSection {
  build('Построение'),
  weekly('Недельные'),
  monthly('Месячные'),
  partnerConfirmed('Подтверждённые'),
  forReview('На проверке');

  const TtReportSection(this.label);
  final String label;

  bool get isPartnerScoped => this == weekly || this == monthly;
  bool get isBuilder => this == build || isPartnerScoped;
}

enum TtPartnerScope {
  all('Все'),
  confirmed('Подтверждённые');

  const TtPartnerScope(this.label);
  final String label;
}

enum TtReportType {
  time('Время'),
  expenses('Расходы'),
  uninvoiced('Не выставлено'),
  projectBudget('Бюджет');

  const TtReportType(this.label);
  final String label;

  List<TtReportGroupBy> get groups => switch (this) {
    time => const [
      TtReportGroupBy.projects,
      TtReportGroupBy.clients,
      TtReportGroupBy.tasks,
      TtReportGroupBy.team,
    ],
    expenses => const [
      TtReportGroupBy.projects,
      TtReportGroupBy.clients,
      TtReportGroupBy.categories,
      TtReportGroupBy.team,
    ],
    uninvoiced || projectBudget => const [],
  };

  TtReportGroupBy? get defaultGroup => groups.isEmpty ? null : groups.first;
}

enum TtReportGroupBy {
  projects('projects', 'Проекты'),
  clients('clients', 'Клиенты'),
  tasks('tasks', 'Задачи'),
  categories('categories', 'Категории'),
  team('team', 'Команда');

  const TtReportGroupBy(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

enum TtPeriodGranularity {
  week('Неделя'),
  month('Месяц'),
  quarter('Квартал'),
  year('Год'),
  all('Всё время');

  const TtPeriodGranularity(this.label);
  final String label;
}

enum TtReviewPriority {
  red('red', 'Срочно'),
  yellow('yellow', 'Не срочно'),
  green('green', 'Можно подождать');

  const TtReviewPriority(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static TtReviewPriority parse(Object? raw) {
    return switch ('${raw ?? ''}'.trim().toLowerCase()) {
      'red' => red,
      'green' => green,
      _ => yellow,
    };
  }
}

class TtReportQuery extends Equatable {
  const TtReportQuery({
    required this.type,
    required this.dateFrom,
    required this.dateTo,
    this.groupBy,
    this.userIds = const [],
    this.projectIds = const [],
    this.clientId = '',
    this.includeFixedFee = true,
    this.partnerConfirmedOnly = false,
    this.page = 1,
    this.perPage = 100,
  });

  final TtReportType type;
  final String dateFrom;
  final String dateTo;
  final TtReportGroupBy? groupBy;
  final List<int> userIds;
  final List<String> projectIds;
  final String clientId;
  final bool includeFixedFee;
  final bool partnerConfirmedOnly;
  final int page;
  final int perPage;

  String get endpointPath {
    const base = '/api/v1/time-tracking/reports';
    final g = (groupBy ?? type.defaultGroup)?.apiValue ?? 'projects';
    return switch (type) {
      TtReportType.time => '$base/time/$g',
      TtReportType.expenses => '$base/expenses/$g',
      TtReportType.uninvoiced => '$base/uninvoiced',
      TtReportType.projectBudget => '$base/project-budget',
    };
  }

  Map<String, String> toQueryParameters() => {
    ..._filters(),
    'page': '$page',
    'per_page': '${perPage.clamp(1, 500)}',
  };

  Map<String, String> toExportParameters(TtExportFormat format) => {
    ..._filters(),
    'format': format.apiValue,
    if (type == TtReportType.time) 'export': format.timeExport,
  };

  TtReportQuery withPage(int page, {int? perPage}) => TtReportQuery(
    type: type,
    dateFrom: dateFrom,
    dateTo: dateTo,
    groupBy: groupBy,
    userIds: userIds,
    projectIds: projectIds,
    clientId: clientId,
    includeFixedFee: includeFixedFee,
    partnerConfirmedOnly: partnerConfirmedOnly,
    page: page,
    perPage: perPage ?? this.perPage,
  );

  Map<String, String> _filters() {
    final p = <String, String>{
      'dateFrom': dateFrom,
      'dateTo': dateTo,
      'from': dateFrom,
      'to': dateTo,
    };
    if (projectIds.isNotEmpty) {
      p['project_id'] = projectIds.join(',');
    }
    if (clientId.isNotEmpty) {
      p['client_id'] = clientId;
    }
    if (userIds.isNotEmpty) {
      p['user_id'] = userIds.join(',');
    }
    if (!includeFixedFee) {
      p['include_fixed_fee'] = 'false';
    }
    if (partnerConfirmedOnly) {
      p['partnerConfirmedOnly'] = 'true';
    }
    return p;
  }

  @override
  List<Object?> get props => [
    type,
    dateFrom,
    dateTo,
    groupBy,
    userIds,
    projectIds,
    clientId,
    includeFixedFee,
    partnerConfirmedOnly,
    page,
    perPage,
  ];
}

enum TtExportFormat {
  xlsx('xlsx', 'summary'),
  csv('csv', 'detail');

  const TtExportFormat(this.apiValue, this.timeExport);
  final String apiValue;
  final String timeExport;
}

class TtReportFile {
  const TtReportFile({required this.name, required this.bytes});

  final String name;
  final List<int> bytes;
}

class TtReportFilterUser {
  const TtReportFilterUser({
    required this.id,
    required this.displayName,
    this.email = '',
    this.initials = '',
  });

  final int id;
  final String displayName;
  final String email;
  final String initials;
}

class TtReportUserBreakdown {
  const TtReportUserBreakdown({
    required this.name,
    this.userId = 0,
    this.hours = 0,
    this.billableHours = 0,
    this.amount = 0,
    this.totalAmount = 0,
    this.currency = '',
    this.entries = const [],
    this.projects = const [],
    this.entriesTotal = 0,
    this.entriesTruncated = false,
  });

  final int userId;
  final List<TtReportEntry> entries;
  final List<TtReportEntry> projects;
  final int entriesTotal;
  final bool entriesTruncated;

  final String name;
  final double hours;
  final double billableHours;
  final double amount;
  final double totalAmount;
  final String currency;
}

class TtReportCurrencyBucket {
  const TtReportCurrencyBucket({
    required this.currency,
    this.totalAmount = 0,
    this.billableAmount = 0,
    this.uninvoicedAmount = 0,
    this.uninvoicedExpenses = 0,
    this.budget = 0,
    this.spent = 0,
  });

  final String currency;
  final double totalAmount;
  final double billableAmount;
  final double uninvoicedAmount;
  final double uninvoicedExpenses;
  final double budget;
  final double spent;
}

class TtReportTotals {
  const TtReportTotals({
    this.totalHours = 0,
    this.billableHours = 0,
    this.totalAmount = 0,
    this.billableAmount = 0,
    this.uninvoicedHours = 0,
    this.uninvoicedAmount = 0,
    this.uninvoicedExpenses = 0,
    this.byCurrency = const [],
  });

  final double totalHours;
  final double billableHours;
  final double totalAmount;
  final double billableAmount;
  final double uninvoicedHours;
  final double uninvoicedAmount;
  final double uninvoicedExpenses;
  final List<TtReportCurrencyBucket> byCurrency;

  double get nonBillableHours =>
      (totalHours - billableHours).clamp(0, double.infinity);
}

class TtReportRow {
  const TtReportRow({
    required this.title,
    this.subtitle = '',
    this.projectId = '',
    this.clientId = '',
    this.userId = 0,
    this.currency = '',
    this.totalHours = 0,
    this.billableHours = 0,
    this.billableAmount = 0,
    this.totalAmount = 0,
    this.uninvoicedHours = 0,
    this.uninvoicedExpenses = 0,
    this.uninvoicedAmount = 0,
    this.budgetBy = 'none',
    this.budgetIsMonthly = false,
    this.budget = 0,
    this.budgetSpent = 0,
    this.budgetRemaining = 0,
    this.budgetHoursBudget = 0,
    this.budgetHoursSpent = 0,
    this.budgetMoneyBudget = 0,
    this.budgetMoneySpent = 0,
    this.progressPercent,
    this.users = const [],
  });

  final String title;
  final String subtitle;
  final String projectId;
  final String clientId;
  final int userId;
  final String currency;

  final double totalHours;
  final double billableHours;
  final double billableAmount;
  final double totalAmount;

  final double uninvoicedHours;
  final double uninvoicedExpenses;
  final double uninvoicedAmount;

  final String budgetBy;
  final bool budgetIsMonthly;
  final double budget;
  final double budgetSpent;
  final double budgetRemaining;
  final double budgetHoursBudget;
  final double budgetHoursSpent;
  final double budgetMoneyBudget;
  final double budgetMoneySpent;
  final double? progressPercent;

  final List<TtReportUserBreakdown> users;

  String get searchHaystack => [
    title,
    subtitle,
    currency,
    projectId,
    for (final u in users) u.name,
  ].join(' ').toLowerCase();
}

class TtReportPage {
  const TtReportPage({
    required this.rows,
    required this.page,
    required this.totalPages,
    required this.totalEntries,
    this.nextPage,
    this.totals,
  });

  final List<TtReportRow> rows;
  final int page;
  final int totalPages;
  final int totalEntries;
  final int? nextPage;
  final TtReportTotals? totals;

  bool get hasMore => nextPage != null && page < totalPages;
}
