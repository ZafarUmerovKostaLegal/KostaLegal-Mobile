import 'package:dartz/dartz.dart';

import '../../../../core/error/failures.dart';
import '../entities/expense.dart';
import '../entities/expense_sections.dart';

abstract class ExpensesRepository {
  Future<Either<Failure, List<Expense>>> list({
    ExpensesListQuery query = const ExpensesListQuery(),
  });

  Future<Either<Failure, ExpensesListResult>> listPage(ExpensesListQuery query);

  Future<Either<Failure, CashLedger>> cash({String? search});

  Future<Either<Failure, Expense>> getById(String id);

  Future<Either<Failure, Expense>> create(CreateExpenseParams params);

  Future<Either<Failure, Expense>> update(
    String id,
    UpdateExpenseParams params,
  );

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
    String kind = 'payment_document',
  });

  Future<Either<Failure, List<ExpenseCategoryOption>>> projectCategories(
    String projectId,
  );

  Future<Either<Failure, CbuRates>> cbuRates(String date);
}
