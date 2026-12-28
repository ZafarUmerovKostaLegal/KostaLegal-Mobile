import 'dart:typed_data';

import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/expense.dart';
import '../entities/expense_sections.dart';
import '../expense_form.dart';

abstract class ExpensesRepository {
  Future<Either<Failure, List<Expense>>> list({
    ExpensesListQuery query = const ExpensesListQuery(),
  });

  Future<Either<Failure, ExpensesListResult>> listPage(ExpensesListQuery query);

  Future<Either<Failure, CashLedger>> cash({String? search});

  Future<Either<Failure, Expense>> getById(String id);

  Future<Either<Failure, Expense>> create(ExpenseInput input);

  Future<Either<Failure, Expense>> update(String id, ExpenseInput input);

  Future<Either<Failure, void>> delete(String id);

  Future<Either<Failure, Expense>> submitAction({
    required String id,
    required ExpenseAction action,
    String? reason,
  });

  Future<Either<Failure, Expense>> uploadAttachment({
    required String id,
    required String filePath,
    required String fileName,
    ExpenseFileKind kind = ExpenseFileKind.document,
  });

  Future<Either<Failure, Expense>> deleteAttachment(
    String id,
    String attachmentId,
  );

  Future<Either<Failure, Uint8List>> attachmentFile(
    String id,
    String attachmentId,
  );

  Future<Either<Failure, List<ExpensePerson>>> partners();

  Future<Either<Failure, List<ExpensePerson>>> authors();

  Future<Either<Failure, List<ExpenseProjectOption>>> projects();

  Future<Either<Failure, ApprovalRouting>> approvalRouting();

  Future<Either<Failure, List<ExpenseCategoryOption>>> projectCategories(
    String projectId,
  );

  Future<Either<Failure, CbuRates>> cbuRates(String date);
}
