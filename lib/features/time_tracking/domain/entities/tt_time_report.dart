import 'package:equatable/equatable.dart';

class TimeReportRow extends Equatable {
  const TimeReportRow({
    this.date = '',
    this.initials = '',
    this.task = '',
    this.description = '',
    this.hours = '',
    this.rate = '',
    this.amount = '',
  });

  final String date;
  final String initials;
  final String task;
  final String description;
  final String hours;
  final String rate;
  final String amount;

  bool get isEmpty => props.every((value) => (value! as String).trim().isEmpty);

  TimeReportRow copyWith({
    String? task,
    String? description,
    String? hours,
    String? rate,
    String? amount,
  }) => TimeReportRow(
    date: date,
    initials: initials,
    task: task ?? this.task,
    description: description ?? this.description,
    hours: hours ?? this.hours,
    rate: rate ?? this.rate,
    amount: amount ?? this.amount,
  );

  @override
  List<Object?> get props => [
    date,
    initials,
    task,
    description,
    hours,
    rate,
    amount,
  ];
}

class TimeReportPerson extends Equatable {
  const TimeReportPerson({
    this.initials = '',
    this.name = '',
    this.title = '',
    this.hours = '',
    this.rate = '',
    this.amount = '',
  });

  final String initials;
  final String name;
  final String title;
  final String hours;
  final String rate;
  final String amount;

  bool get isEmpty => props.every((value) => (value! as String).trim().isEmpty);

  TimeReportPerson copyWith({
    String? title,
    String? hours,
    String? rate,
    String? amount,
  }) => TimeReportPerson(
    initials: initials,
    name: name,
    title: title ?? this.title,
    hours: hours ?? this.hours,
    rate: rate ?? this.rate,
    amount: amount ?? this.amount,
  );

  @override
  List<Object?> get props => [initials, name, title, hours, rate, amount];
}

class TimeReport extends Equatable {
  const TimeReport({
    required this.currency,
    this.time = const [],
    this.mehnat = const [],
    this.fixedFees = const [],
    this.expenses = const [],
    this.people = const [],
    this.timeHours = '',
    this.timeAmount = '',
    this.mehnatHours = '',
    this.mehnatAmount = '',
    this.fixedFeesAmount = '',
    this.expensesAmount = '',
    this.totalHours = '',
    this.totalAmount = '',
    this.title = '',
  });

  final String currency;
  final List<TimeReportRow> time;
  final List<TimeReportRow> mehnat;
  final List<TimeReportRow> fixedFees;
  final List<TimeReportRow> expenses;
  final List<TimeReportPerson> people;
  final String timeHours;
  final String timeAmount;
  final String mehnatHours;
  final String mehnatAmount;
  final String fixedFeesAmount;
  final String expensesAmount;
  final String totalHours;
  final String totalAmount;
  final String title;

  bool get isEmpty =>
      time.isEmpty && mehnat.isEmpty && fixedFees.isEmpty && expenses.isEmpty;

  TimeReport copyWith({
    List<TimeReportRow>? time,
    List<TimeReportRow>? mehnat,
    List<TimeReportRow>? fixedFees,
    List<TimeReportRow>? expenses,
    List<TimeReportPerson>? people,
    String? timeHours,
    String? timeAmount,
    String? mehnatHours,
    String? mehnatAmount,
    String? fixedFeesAmount,
    String? expensesAmount,
    String? totalHours,
    String? title,
  }) => TimeReport(
    currency: currency,
    time: time ?? this.time,
    mehnat: mehnat ?? this.mehnat,
    fixedFees: fixedFees ?? this.fixedFees,
    expenses: expenses ?? this.expenses,
    people: people ?? this.people,
    timeHours: timeHours ?? this.timeHours,
    timeAmount: timeAmount ?? this.timeAmount,
    mehnatHours: mehnatHours ?? this.mehnatHours,
    mehnatAmount: mehnatAmount ?? this.mehnatAmount,
    fixedFeesAmount: fixedFeesAmount ?? this.fixedFeesAmount,
    expensesAmount: expensesAmount ?? this.expensesAmount,
    totalHours: totalHours ?? this.totalHours,
    totalAmount: totalAmount,
    title: title ?? this.title,
  );

  @override
  List<Object?> get props => [
    currency,
    time,
    mehnat,
    fixedFees,
    expenses,
    people,
    timeHours,
    timeAmount,
    mehnatHours,
    mehnatAmount,
    fixedFeesAmount,
    expensesAmount,
    totalHours,
    totalAmount,
    title,
  ];
}
