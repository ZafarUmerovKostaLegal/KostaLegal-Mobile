import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense_sections.dart';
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

  test('a saved expense survives a reload failure and is selected', () async {
    await dispatch<ExpensesReady>(start);
    const saved = Expense(
      id: 'new',
      amount: 25.5,
      currency: 'UZS',
      status: ExpenseStatus.draft,
      description: 'Supplies',
    );
    repository.onList = (_) async => const Left(NetworkFailure('offline'));
    final ready = await dispatch<ExpensesReady>(
      const ExpensesSaved(saved),
      (state) => state.selected == saved,
    );
    expect(ready.items, [saved, draft]);
    expect(ready.actionError, isNull);
  });

  test(
    'receipts stop at the first refusal and drop a duplicate send',
    () async {
      await dispatch<ExpensesReady>(start);
      final detail = Completer<Either<Failure, Expense>>();
      repository.onDetail = (_) => detail.future;
      const event = ExpensesReceiptsAdded('existing', [
        (path: '/a.pdf', name: 'a.pdf'),
        (path: '/b.pdf', name: 'b.pdf'),
      ]);
      final completed = dispatch<ExpensesReady>(
        event,
        (state) => !state.busy && state.actionError != null,
      );
      await bloc.stream.firstWhere(
        (state) => state is ExpensesReady && state.busy,
      );
      bloc.add(event);
      repository.uploadFailure = const ServerFailure('too big');
      detail.complete(const Right(draft));
      final ready = await completed;
      expect(ready.actionError, 'too big');
      expect(repository.uploads, [
        ('existing', 'a.pdf', ExpenseFileKind.receipt),
        ('existing', 'b.pdf', ExpenseFileKind.receipt),
      ]);
    },
  );

  test('a removed file refreshes the expense', () async {
    await dispatch<ExpensesReady>(start);
    final ready = await dispatch<ExpensesReady>(
      const ExpensesFileDeleted('existing', 'a1'),
      (state) => !state.busy,
    );
    expect(repository.removedFiles, [('existing', 'a1')]);
    expect(ready.actionMessage, 'Файл удалён');
  });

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

  group('long lists', () {
    Expense row(int id) => Expense(
      id: '$id',
      amount: 1,
      currency: 'UZS',
      status: ExpenseStatus.approved,
      description: 'Row $id',
      paymentMethod: 'cash',
    );

    test('loads the next page without repeats', () async {
      repository.onPage = (query) async {
        final skip = query.skip ?? 0;
        return Right(
          ExpensesListResult(
            items: [
              for (var i = skip; i < 150 && i < skip + query.limit; i++) row(i),
              if (skip > 0) row(0),
            ],
            total: 150,
          ),
        );
      };
      final first = await dispatch<ExpensesReady>(start);
      expect((first.items.length, first.hasMore), (100, true));
      final all = await dispatch<ExpensesReady>(
        const ExpensesMoreRequested(),
        (state) => !state.loadingMore,
      );
      expect((all.items.length, all.hasMore), (150, false));
      expect(repository.queries.last.skip, 100);
    });

    test('keeps the loaded rows when the next page fails', () async {
      repository.onPage = (query) async => query.skip == null
          ? Right(ExpensesListResult(items: [row(1)], total: 2))
          : const Left(NetworkFailure('offline'));
      await dispatch<ExpensesReady>(start);
      final failed = await dispatch<ExpensesReady>(
        const ExpensesMoreRequested(),
        (state) => !state.loadingMore,
      );
      expect(failed.actionError, 'offline');
      expect((failed.items.length, failed.hasMore), (1, true));
    });

    test('counts every status with the same filters', () async {
      await dispatch<ExpensesReady>(start);
      final counted = await dispatch<ExpensesReady>(
        const ExpensesCountsRequested(),
      );
      expect(
        counted.counts.keys,
        unorderedEquals(expenseStatusFilters.map((filter) => filter.$1)),
      );
      expect(counted.items, [draft]);
    });

    test('opens straight on the payout queue', () async {
      final ready = await dispatch<ExpensesReady>(
        const ExpensesStarted(
          authUserId: 31,
          role: 'Сотрудник',
          status: awaitingReimbursementStatus,
        ),
      );
      expect(ready.statusFilter, awaitingReimbursementStatus);
      final query = repository.queries.single;
      expect(query.awaitingReimbursement, isTrue);
      expect((query.status, query.paymentMethod), ('approved', 'cash'));
    });
  });
}
