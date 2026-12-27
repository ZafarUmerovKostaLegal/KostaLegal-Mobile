import 'package:dartz/dartz.dart';

import '../../../core/error/failures.dart';
import 'entities/expense.dart';
import 'repositories/expenses_repository.dart';

class ExpensesWorkflow {
  const ExpensesWorkflow(this._repository);

  final ExpensesRepository _repository;

  static const invalidDraftMessage = 'Укажите сумму и описание';
  static const missingRejectionReason = 'Укажите причину отклонения';

  static String missingReason(ExpenseAction action) => switch (action) {
    ExpenseAction.reject => missingRejectionReason,
    ExpenseAction.revise => 'Напишите, что нужно исправить',
    _ => 'Укажите причину',
  };

  static bool isValidDraft(double? amount, String description) =>
      amount != null &&
      amount.isFinite &&
      amount > 0 &&
      description.trim().isNotEmpty;

  Future<Either<Failure, Expense>> create(CreateExpenseParams params) async {
    if (!isValidDraft(params.amount, params.description)) {
      return const Left(ExpenseValidationFailure(invalidDraftMessage));
    }
    return _repository.create(
      CreateExpenseParams(
        amount: params.amount,
        description: params.description.trim(),
        date: params.date,
        currency: params.currency,
        expenseType: params.expenseType,
        isReimbursable: params.isReimbursable,
        paymentMethod: params.paymentMethod,
        exchangeRate: params.exchangeRate,
        reimbursementCardNumber: params.reimbursementCardNumber,
        projectId: params.projectId,
        expenseCategoryId: params.expenseCategoryId,
        vendor: params.vendor,
        comment: params.comment,
      ),
    );
  }

  Future<Either<Failure, Expense>> update(
    String id,
    UpdateExpenseParams params,
  ) async {
    if (!isValidDraft(params.amount, params.description)) {
      return const Left(ExpenseValidationFailure(invalidDraftMessage));
    }
    return _repository.update(id, params);
  }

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
