import 'package:equatable/equatable.dart';

import 'tt_invoice.dart';

enum CombinedAllocation {
  hours('По часам'),
  equal('Поровну');

  const CombinedAllocation(this.label);

  final String label;
}

enum CombinedLayout {
  merged('Одна таблица'),
  perProject('По проектам');

  const CombinedLayout(this.label);

  final String label;
}

class CombinedPayer extends Equatable {
  const CombinedPayer({required this.clientId, required this.percent});

  final String clientId;
  final double percent;

  @override
  List<Object?> get props => [clientId, percent];
}

class CombinedTemplate extends Equatable {
  const CombinedTemplate({
    required this.id,
    required this.name,
    required this.payerId,
    required this.projectIds,
    this.allocation = CombinedAllocation.hours,
    this.layout = CombinedLayout.merged,
    this.feeTitle = '',
    this.split = const [],
  });

  final String id;
  final String name;
  final String payerId;
  final List<String> projectIds;
  final CombinedAllocation allocation;
  final CombinedLayout layout;
  final String feeTitle;
  final List<CombinedPayer> split;

  @override
  List<Object?> get props => [
    id,
    name,
    payerId,
    projectIds,
    allocation,
    layout,
    feeTitle,
    split,
  ];
}

class CombinedStaff extends Equatable {
  const CombinedStaff({
    required this.id,
    this.name = '',
    this.email = '',
    this.initials = '',
    this.position = '',
  });

  final int id;
  final String name;
  final String email;
  final String initials;
  final String position;

  @override
  List<Object?> get props => [id, name, email, initials, position];
}

class CombinedPack extends Equatable {
  const CombinedPack({
    required this.project,
    this.clientName = '',
    this.time = const [],
    this.expenses = const [],
    this.unsigned = 0,
  });

  final TtInvoiceProject project;
  final String clientName;
  final List<TtUnbilledTime> time;
  final List<TtUnbilledExpense> expenses;
  final int unsigned;

  bool get isEmpty => time.isEmpty && expenses.isEmpty;

  @override
  List<Object?> get props => [project, clientName, time, expenses, unsigned];
}

class CombinedShare extends Equatable {
  const CombinedShare({
    required this.name,
    required this.percent,
    this.clientName = '',
    this.fees = 0,
    this.expenses = 0,
    required this.total,
  });

  final String name;
  final String clientName;
  final double percent;
  final double fees;
  final double expenses;
  final double total;

  @override
  List<Object?> get props => [name, clientName, percent, fees, expenses, total];
}

class CombinedLine extends Equatable {
  const CombinedLine({
    required this.date,
    required this.user,
    this.initials = '',
    this.task = '',
    this.description = '',
    this.hours = 0,
    this.rate = 0,
    this.amount = 0,
    this.flatFee = false,
  });

  final String date;
  final String user;
  final String initials;
  final String task;
  final String description;
  final double hours;
  final double rate;
  final double amount;
  final bool flatFee;

  @override
  List<Object?> get props => [
    date,
    user,
    initials,
    task,
    description,
    hours,
    rate,
    amount,
    flatFee,
  ];
}

class CombinedPerson extends Equatable {
  const CombinedPerson({
    required this.initials,
    required this.name,
    this.title = '',
    this.hours = 0,
    this.rate = 0,
    this.amount = 0,
    this.entries,
  });

  final String initials;
  final String name;
  final String title;
  final double hours;
  final double rate;
  final double amount;
  final int? entries;

  @override
  List<Object?> get props => [
    initials,
    name,
    title,
    hours,
    rate,
    amount,
    entries,
  ];
}

class CombinedProject extends Equatable {
  const CombinedProject({
    required this.name,
    this.pageTitle = '',
    this.lines = const [],
    this.summary = const [],
  });

  final String name;
  final String pageTitle;
  final List<CombinedLine> lines;
  final List<CombinedPerson> summary;

  @override
  List<Object?> get props => [name, pageTitle, lines, summary];
}

class CombinedExpense extends Equatable {
  const CombinedExpense({
    required this.description,
    required this.date,
    required this.amount,
    this.projectName = '',
  });

  final String description;
  final String date;
  final double amount;
  final String projectName;

  @override
  List<Object?> get props => [description, date, amount, projectName];
}

class CombinedReport extends Equatable {
  const CombinedReport({
    required this.feeTitle,
    required this.currency,
    this.layout = CombinedLayout.merged,
    this.projects = const [],
    this.people = const [],
    this.expenses = const [],
    this.shares = const [],
    this.totalHours = 0,
    this.totalFees = 0,
    this.totalExpenses = 0,
  });

  final String feeTitle;
  final String currency;
  final CombinedLayout layout;
  final List<CombinedProject> projects;
  final List<CombinedPerson> people;
  final List<CombinedExpense> expenses;
  final List<CombinedShare> shares;
  final double totalHours;
  final double totalFees;
  final double totalExpenses;

  double get total => totalFees + totalExpenses;

  @override
  List<Object?> get props => [
    feeTitle,
    currency,
    layout,
    projects,
    people,
    expenses,
    shares,
    totalHours,
    totalFees,
    totalExpenses,
  ];
}

class CombinedDraft extends Equatable {
  const CombinedDraft({
    required this.clientId,
    required this.issueDate,
    required this.dueDate,
    required this.currency,
    required this.amount,
    required this.serviceDescription,
    required this.clientNote,
    required this.internalNote,
    this.number = '',
    this.periodFrom = '',
    this.periodTo = '',
    this.timeIds = const [],
    this.expenseIds = const [],
    this.main = true,
  });

  final String clientId;
  final String issueDate;
  final String dueDate;
  final String currency;
  final double amount;
  final String serviceDescription;
  final String clientNote;
  final String internalNote;
  final String number;
  final String periodFrom;
  final String periodTo;
  final List<String> timeIds;
  final List<String> expenseIds;
  final bool main;

  @override
  List<Object?> get props => [
    clientId,
    issueDate,
    dueDate,
    currency,
    amount,
    serviceDescription,
    clientNote,
    internalNote,
    number,
    periodFrom,
    periodTo,
    timeIds,
    expenseIds,
    main,
  ];
}
