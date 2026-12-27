import 'package:equatable/equatable.dart';

enum StatsKind {
  project('Проект', 'Проекты'),
  team('Команда', 'Команды'),
  person('Сотрудник', 'Люди');

  const StatsKind(this.label, this.plural);

  final String label;
  final String plural;
}

class StatsSubject extends Equatable {
  const StatsSubject({required this.id, required this.name, this.note = ''});

  final String id;
  final String name;
  final String note;

  @override
  List<Object?> get props => [id, name, note];
}

class StatsMoney extends Equatable {
  const StatsMoney(this.currency, this.amount, this.paid);

  final String currency;
  final double amount;
  final double paid;

  @override
  List<Object?> get props => [currency, amount, paid];
}

class StatsSummary extends Equatable {
  const StatsSummary({
    this.hours = 0,
    this.billableHours = 0,
    this.amount = 0,
    this.currency = 'USD',
    this.paid = 0,
    this.paidCurrency = 'USD',
    this.paidPerHour = 0,
    this.packageFees = 0,
    this.money,
  });

  final double hours;
  final double billableHours;
  final double amount;
  final String currency;
  final double paid;
  final String paidCurrency;
  final double paidPerHour;
  final double packageFees;
  final List<StatsMoney>? money;

  double get nonBillableHours =>
      hours > billableHours ? hours - billableHours : 0;

  @override
  List<Object?> get props => [
    hours,
    billableHours,
    amount,
    currency,
    paid,
    paidCurrency,
    paidPerHour,
    packageFees,
    money,
  ];
}

class StatsDay extends Equatable {
  const StatsDay({
    required this.date,
    required this.hours,
    this.billableHours = 0,
  });

  final DateTime date;
  final double hours;
  final double billableHours;

  @override
  List<Object?> get props => [date, hours, billableHours];
}

class StatsShare extends Equatable {
  const StatsShare({
    required this.name,
    required this.billableHours,
    required this.nonBillableHours,
  });

  static const serverLimit = 12;

  final String name;
  final double billableHours;
  final double nonBillableHours;

  double get hours => billableHours + nonBillableHours;

  @override
  List<Object?> get props => [name, billableHours, nonBillableHours];
}

class StatsRow extends Equatable {
  const StatsRow({
    this.person = '',
    this.project = '',
    this.client = '',
    this.task = '',
    this.team = '',
    this.partner = '',
    this.period = '',
    this.hours = 0,
    this.amount = 0,
    this.paid = 0,
    this.currency = 'USD',
    this.paymentCurrency = '',
  });

  final String person;
  final String project;
  final String client;
  final String task;
  final String team;
  final String partner;
  final String period;
  final double hours;
  final double amount;
  final double paid;
  final String currency;
  final String paymentCurrency;

  String get paidCurrency =>
      paymentCurrency.isEmpty ? currency : paymentCurrency;

  @override
  List<Object?> get props => [
    person,
    project,
    client,
    task,
    team,
    partner,
    period,
    hours,
    amount,
    paid,
    currency,
    paymentCurrency,
  ];
}

class StatsReport extends Equatable {
  const StatsReport({
    this.summary = const StatsSummary(),
    this.days = const [],
    this.people = const [],
    this.projects = const [],
    this.clients = const [],
    this.rows = const [],
    this.total = 0,
  });

  final StatsSummary summary;
  final List<StatsDay> days;
  final List<StatsShare> people;
  final List<StatsShare> projects;
  final List<StatsShare> clients;
  final List<StatsRow> rows;
  final int total;

  bool get complete => rows.length >= total;

  StatsReport withMore(List<StatsRow> more) => StatsReport(
    summary: summary,
    days: days,
    people: people,
    projects: projects,
    clients: clients,
    rows: [...rows, ...more],
    total: total,
  );

  @override
  List<Object?> get props => [
    summary,
    days,
    people,
    projects,
    clients,
    rows,
    total,
  ];
}
