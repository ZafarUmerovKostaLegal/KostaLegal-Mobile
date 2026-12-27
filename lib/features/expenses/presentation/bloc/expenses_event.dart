import 'package:equatable/equatable.dart';

import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';

abstract class ExpensesEvent extends Equatable {
  const ExpensesEvent();

  @override
  List<Object?> get props => [];
}

class ExpensesStarted extends ExpensesEvent {
  const ExpensesStarted({
    required this.authUserId,
    this.role,
    this.position,
    this.section = ExpenseSection.company,
  });

  final int authUserId;
  final String? role;
  final String? position;

  final ExpenseSection section;

  @override
  List<Object?> get props => [authUserId, role, position, section];
}

class ExpensesSectionChanged extends ExpensesEvent {
  const ExpensesSectionChanged(this.section);

  final ExpenseSection section;

  @override
  List<Object?> get props => [section];
}

class ExpensesFiltersChanged extends ExpensesEvent {
  const ExpensesFiltersChanged(this.filters);

  final ExpenseFilters filters;

  @override
  List<Object?> get props => [filters];
}

class ExpensesRefreshed extends ExpensesEvent {
  const ExpensesRefreshed();
}

class ExpensesStatusFilterChanged extends ExpensesEvent {
  const ExpensesStatusFilterChanged(this.status);

  final String? status;

  @override
  List<Object?> get props => [status];
}

class ExpensesCreateSubmitted extends ExpensesEvent {
  const ExpensesCreateSubmitted({
    required this.amount,
    required this.description,
    required this.date,
    this.requestId,
  });

  final double amount;
  final String description;
  final DateTime date;
  final Object? requestId;

  @override
  List<Object?> get props => [amount, description, date, requestId];
}

class ExpensesUpdateSubmitted extends ExpensesEvent {
  const ExpensesUpdateSubmitted({
    required this.id,
    required this.params,
    this.requestId,
  });

  final String id;
  final UpdateExpenseParams params;
  final Object? requestId;

  @override
  List<Object?> get props => [id, params, requestId];
}

class ExpensesDeleteSubmitted extends ExpensesEvent {
  const ExpensesDeleteSubmitted(this.id);

  final String id;

  @override
  List<Object?> get props => [id];
}

class ExpensesActionSubmitted extends ExpensesEvent {
  const ExpensesActionSubmitted({
    required this.id,
    required this.action,
    this.reason,
  });

  final String id;
  final ExpenseAction action;
  final String? reason;

  @override
  List<Object?> get props => [id, action, reason];
}

class ExpensesDetailRequested extends ExpensesEvent {
  const ExpensesDetailRequested(this.id);

  final String id;

  @override
  List<Object?> get props => [id];
}
