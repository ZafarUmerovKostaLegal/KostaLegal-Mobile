import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';

import '../../../../core/error/failures.dart';
import '../entities/expense.dart';
import '../expense_report.dart';

class ExpenseReportFile extends Equatable {
  const ExpenseReportFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  @override
  List<Object?> get props => [name, bytes];
}

abstract class ExpenseReportRepository {
  Future<Either<Failure, List<Expense>>> loadAll(
    List<ExpensesListQuery> queries,
  );

  Set<ExpenseReportColumn> columns(ExpenseReportScope scope);

  Future<void> saveColumns(
    ExpenseReportScope scope,
    Set<ExpenseReportColumn> columns,
  );

  Future<Either<Failure, ExpenseReportFile>> fullReport(
    ExpenseReportDocument document,
  );

  Future<Either<Failure, ExpenseReportFile>> tableReport(
    ExpenseReportDocument document,
  );
}
