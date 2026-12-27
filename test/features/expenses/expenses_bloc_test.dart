import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expenses_bloc.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expenses_event.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expenses_state.dart';

import 'expenses_test_support.dart';

void main() {
  late FakeExpensesRepository repository;
  late ExpensesBloc bloc;

  setUp(() {
    repository = FakeExpensesRepository();
    bloc = ExpensesBloc(repository: repository);
  });
  tearDown(() => bloc.close());

  const start = ExpensesStarted(authUserId: 31, role: 'Сотрудник');

  Future<T> dispatch<T extends ExpensesState>(
    ExpensesEvent event, [
    bool Function(T)? where,
  ]) {
    final result = bloc.stream
        .where((state) => state is T && (where?.call(state) ?? true))
        .cast<T>()
        .first
        .timeout(const Duration(seconds: 3));
    bloc.add(event);
    return result;
  }

  test(
    'retry after initial failure retains the authenticated identity',
    () async {
      repository.onList = (_) async => const Left(NetworkFailure('offline'));
      final failure = await dispatch<ExpensesFailure>(start);
      expect(failure.message, 'offline');

      repository.onList = null;
      final ready = await dispatch<ExpensesReady>(const ExpensesRefreshed());
      expect(ready.authUserId, 31);
      expect(ready.role, 'Сотрудник');
      expect(ready.items, [draft]);
    },
  );

  test(
    'failed filter preserves previous selection and rows; retry can clear it',
    () async {
      await dispatch<ExpensesReady>(start);
      repository.onList = (query) async => query.status == 'approved'
          ? const Left(ServerFailure('filter failed'))
          : const Right([]);
      final failed = await dispatch<ExpensesReady>(
        const ExpensesStatusFilterChanged('approved'),
        (state) => !state.refreshing,
      );
      expect(failed.statusFilter, isNull);
      expect(failed.items, [draft]);
      expect(failed.actionError, 'filter failed');

      final filtered = await dispatch<ExpensesReady>(
        const ExpensesStatusFilterChanged('paid'),
        (state) => !state.refreshing,
      );
      expect(filtered.statusFilter, 'paid');
      expect(filtered.actionError, isNull);
      final all = await dispatch<ExpensesReady>(
        const ExpensesStatusFilterChanged(null),
        (state) => !state.refreshing,
      );
      expect(all.statusFilter, isNull);
      expect(repository.queries.map((query) => query.status), [
        null,
        'approved',
        'paid',
        null,
      ]);
    },
  );

  test(
    'create survives a reload failure and drops a simultaneous duplicate',
    () async {
      await dispatch<ExpensesReady>(start);
      const saved = Expense(
        id: 'new',
        amount: 25.5,
        currency: 'UZS',
        status: ExpenseStatus.draft,
        description: 'Supplies',
      );
      final post = Completer<Either<Failure, Expense>>();
      repository.onCreate = (_) => post.future;
      repository.onList = (_) async => const Left(NetworkFailure('offline'));
      final requestId = Object();
      final event = ExpensesCreateSubmitted(
        amount: 25.5,
        description: ' Supplies ',
        date: DateTime(2026, 12, 9),
        requestId: requestId,
      );
      final completed = dispatch<ExpensesReady>(
        event,
        (state) => !state.busy && state.createRequestId == requestId,
      );
      await bloc.stream.firstWhere(
        (state) => state is ExpensesReady && state.busy,
      );
      bloc.add(event);
      post.complete(const Right(saved));

      final ready = await completed;
      expect(repository.creates.single.description, 'Supplies');
      expect(ready.items, [saved, draft]);
      expect(ready.actionMessage, 'Заявка создана');
      expect(ready.actionError, isNull);
    },
  );

  test(
    'a failed write exposes its error and does not reload the list',
    () async {
      await dispatch<ExpensesReady>(start);
      repository.onCreate = (_) async => const Left(ServerFailure('not saved'));
      final state = await dispatch<ExpensesReady>(
        ExpensesCreateSubmitted(
          amount: 50,
          description: 'Cab',
          date: DateTime(2026),
        ),
        (state) => !state.busy,
      );
      expect(state.actionError, 'not saved');
      expect(state.actionMessage, isNull);
      expect(state.items, [draft]);
      expect(repository.queries, hasLength(1));
    },
  );

  test(
    'a queued action is applied after detail and stays out of an obsolete filter',
    () async {
      await dispatch<ExpensesReady>(start);
      await dispatch<ExpensesReady>(
        const ExpensesStatusFilterChanged('draft'),
        (state) => !state.refreshing,
      );
      final detail = Completer<Either<Failure, Expense>>();
      repository.onDetail = (_) => detail.future;
      repository.onAction = (_, _, _) async =>
          Right(draft.copyWith(status: ExpenseStatus.pendingApproval));
      repository.onList = (_) async => const Left(NetworkFailure('offline'));

      await dispatch<ExpensesReady>(
        const ExpensesDetailRequested('existing'),
        (state) => state.detailLoading,
      );
      final submitted = dispatch<ExpensesReady>(
        const ExpensesActionSubmitted(
          id: 'existing',
          action: ExpenseAction.submit,
        ),
        (state) => !state.busy && state.actionMessage != null,
      );
      expect(repository.actions, isEmpty);
      detail.complete(const Right(draft));

      final ready = await submitted;
      expect(ready.items, isEmpty);
      expect(ready.selected?.status, ExpenseStatus.pendingApproval);
      expect(ready.detailLoading, isFalse);
    },
  );

  test('deletion removes the row and names it; a refusal keeps it', () async {
    await dispatch<ExpensesReady>(start);
    repository.writeFailure = const ServerFailure('Нельзя удалить');
    final refused = await dispatch<ExpensesReady>(
      const ExpensesDeleteSubmitted('existing'),
      (state) => !state.busy,
    );
    expect(refused.items, [draft]);
    expect(refused.actionError, 'Нельзя удалить');
    expect(refused.deletedId, isNull);
    await pumpEventQueue();

    repository.writeFailure = null;
    repository.onList = (_) async => const Left(NetworkFailure('offline'));
    final deleted = await dispatch<ExpensesReady>(
      const ExpensesDeleteSubmitted('existing'),
      (state) => !state.busy,
    );
    expect(deleted.items, isEmpty);
    expect(deleted.deletedId, 'existing');
    expect(repository.deletes, ['existing', 'existing']);
  });

  test('an update is validated and becomes the selected expense', () async {
    await dispatch<ExpensesReady>(start);
    final invalid = await dispatch<ExpensesReady>(
      const ExpensesUpdateSubmitted(
        id: 'existing',
        params: UpdateExpenseParams(amount: 0, description: 'x', date: null),
      ),
      (state) => !state.busy,
    );
    expect(invalid.actionError, 'Укажите сумму и описание');
    expect(repository.updates, isEmpty);

    final saved = await dispatch<ExpensesReady>(
      const ExpensesUpdateSubmitted(
        id: 'existing',
        params: UpdateExpenseParams(amount: 5, description: 'x', date: null),
      ),
      (state) => !state.busy,
    );
    expect(saved.selected?.description, 'x');
    expect(saved.actionMessage, 'Изменения сохранены');
  });

  test('detail failure keeps cached data and retry replaces it', () async {
    await dispatch<ExpensesReady>(start);
    const event = ExpensesDetailRequested('existing');
    repository.onDetail = (_) async => const Left(ServerFailure('unavailable'));
    final failed = await dispatch<ExpensesReady>(
      event,
      (state) => !state.detailLoading,
    );
    expect(failed.selected, draft);
    expect(failed.detailError, 'unavailable');

    final detailed = draft.copyWith(description: 'Updated travel');
    repository.onDetail = (_) async => Right(detailed);
    final ready = await dispatch<ExpensesReady>(
      event,
      (state) => !state.detailLoading,
    );
    expect(ready.detailError, isNull);
    expect(ready.selected, detailed);
  });
}
