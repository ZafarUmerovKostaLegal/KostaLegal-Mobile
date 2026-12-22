import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/expenses_workflow.dart';

import 'expenses_test_support.dart';

void main() {
  test(
    'invalid draft amounts and blank descriptions never reach the repository',
    () async {
      final repository = FakeExpensesRepository();
      final workflow = ExpensesWorkflow(repository);
      for (final (amount, description) in [
        (double.nan, 'Travel'),
        (double.infinity, 'Travel'),
        (0.0, 'Travel'),
        (-1.0, 'Travel'),
        (1.0, ' '),
      ]) {
        final result = await workflow.create(
          CreateExpenseParams(
            amount: amount,
            description: description,
            date: DateTime(2026),
          ),
        );
        expect(result.isLeft(), isTrue);
      }
      expect(repository.creates, isEmpty);
    },
  );

  test('reject validates and trims its reason before sending', () async {
    final repository = FakeExpensesRepository();
    final workflow = ExpensesWorkflow(repository);
    final missing = await workflow.submitAction(
      id: draft.id,
      action: ExpenseAction.reject,
      reason: '  ',
    );
    expect(missing.isLeft(), isTrue);
    expect(repository.actions, isEmpty);

    final valid = await workflow.submitAction(
      id: draft.id,
      action: ExpenseAction.reject,
      reason: '  Missing receipt  ',
    );
    expect(valid.isRight(), isTrue);
    expect(repository.actions.single, (
      draft.id,
      ExpenseAction.reject,
      'Missing receipt',
    ));
  });
}
