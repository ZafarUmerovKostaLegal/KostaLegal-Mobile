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
    this.status,
  });

  final int authUserId;
  final String? role;
  final String? position;

  final ExpenseSection section;
  final String? status;

  @override
  List<Object?> get props => [authUserId, role, position, section, status];
}

class ExpensesMoreRequested extends ExpensesEvent {
  const ExpensesMoreRequested();
}

class ExpensesCountsRequested extends ExpensesEvent {
  const ExpensesCountsRequested();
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

class ExpensesSaved extends ExpensesEvent {
  const ExpensesSaved(this.expense);

  final Expense expense;

  @override
  List<Object?> get props => [expense];
}

typedef ExpenseUpload = ({String path, String name});

class ExpensesReceiptsAdded extends ExpensesEvent {
  const ExpensesReceiptsAdded(this.id, this.files);

  final String id;
  final List<ExpenseUpload> files;

  @override
  List<Object?> get props => [id, files];
}

class ExpensesFileDeleted extends ExpensesEvent {
  const ExpensesFileDeleted(this.id, this.attachmentId);

  final String id;
  final String attachmentId;

  @override
  List<Object?> get props => [id, attachmentId];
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
