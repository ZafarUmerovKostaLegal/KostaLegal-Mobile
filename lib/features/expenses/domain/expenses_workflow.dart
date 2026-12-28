import 'package:dartz/dartz.dart';

import '../../../core/error/failures.dart';
import 'entities/expense.dart';
import 'repositories/expenses_repository.dart';

class ExpensesWorkflow {
  const ExpensesWorkflow(this._repository);

  final ExpensesRepository _repository;

  static const missingRejectionReason = 'Укажите причину отклонения';

  static String missingReason(ExpenseAction action) => switch (action) {
    ExpenseAction.reject => missingRejectionReason,
    ExpenseAction.revise => 'Напишите, что нужно исправить',
    _ => 'Укажите причину',
  };

  Future<Either<Failure, Expense>> submitAction({
    required String id,
    required ExpenseAction action,
    String? reason,
  }) async {
    final trimmed = reason?.trim();
    if (action.needsReason && (trimmed == null || trimmed.isEmpty)) {
      return Left(ExpenseValidationFailure(missingReason(action)));
    }
    return _repository.submitAction(id: id, action: action, reason: trimmed);
  }
}

class ExpenseValidationFailure extends Failure {
  const ExpenseValidationFailure(super.message);
}
