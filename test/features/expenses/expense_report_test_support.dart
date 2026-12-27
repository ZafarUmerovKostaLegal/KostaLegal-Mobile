import 'dart:async';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/expense_report.dart';
import 'package:kosta_legal/features/expenses/domain/repositories/expense_report_repository.dart';

Expense expense(
  String id, {
  double amount = 1000,
  double? usd,
  ExpenseStatus status = ExpenseStatus.approved,
  String description = '',
  String? type = 'transport',
  String? subtype,
  String? payment = 'cash',
  bool reimbursable = false,
  DateTime? date,
  String? author,
  String? authorEmail,
  String? partner,
  String? partnerEmail,
  int? partnerUserId,
  String? purpose,
  String? comment,
  String? vendor,
  String? projectId,
  String? projectName,
  DateTime? createdAt,
}) => Expense(
  id: id,
  amount: amount,
  currency: 'UZS',
  status: status,
  description: description,
  expenseType: type,
  expenseSubtype: subtype,
  paymentMethod: payment,
  isReimbursable: reimbursable,
  equivalentAmount: usd,
  date: date,
  authorName: author,
  authorEmail: authorEmail,
  partnerName: partner,
  partnerEmail: partnerEmail,
  partnerUserId: partnerUserId,
  businessPurpose: purpose,
  comment: comment,
  vendor: vendor,
  projectId: projectId,
  projectName: projectName,
  createdAt: createdAt,
);

class FakeExpenseReportRepository implements ExpenseReportRepository {
  List<Expense> rows = const [];
  Failure? failure;
  Failure? exportFailure;
  final gates = <Completer<void>>[];
  final loads = <List<ExpensesListQuery>>[];
  final saved = <ExpenseReportScope, Set<ExpenseReportColumn>>{};
  final full = <ExpenseReportDocument>[];
  final tables = <ExpenseReportDocument>[];
  List<Expense> Function(List<ExpensesListQuery>)? onLoad;

  @override
  Future<Either<Failure, List<Expense>>> loadAll(
    List<ExpensesListQuery> queries,
  ) async {
    loads.add(queries);
    final result = onLoad?.call(queries) ?? rows;
    if (gates.length >= loads.length) await gates[loads.length - 1].future;
    final error = failure;
    return error == null ? Right(result) : Left(error);
  }

  @override
  Set<ExpenseReportColumn> columns(ExpenseReportScope scope) =>
      saved[scope] ?? ExpenseReportColumn.defaults(scope);

  @override
  Future<void> saveColumns(
    ExpenseReportScope scope,
    Set<ExpenseReportColumn> columns,
  ) async => saved[scope] = columns;

  Either<Failure, ExpenseReportFile> _file(String name) {
    final error = exportFailure;
    return error == null
        ? Right(ExpenseReportFile(name: name, bytes: Uint8List(1)))
        : Left(error);
  }

  @override
  Future<Either<Failure, ExpenseReportFile>> fullReport(
    ExpenseReportDocument document,
  ) async {
    full.add(document);
    return _file('full.xlsx');
  }

  @override
  Future<Either<Failure, ExpenseReportFile>> tableReport(
    ExpenseReportDocument document,
  ) async {
    tables.add(document);
    return _file('table.xlsx');
  }
}
