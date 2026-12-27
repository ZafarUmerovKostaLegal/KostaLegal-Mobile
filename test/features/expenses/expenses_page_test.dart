import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/domain/repositories/auth_repository.dart';
import 'package:kosta_legal/features/auth/domain/usecases/check_auth_status.dart';
import 'package:kosta_legal/features/auth/domain/usecases/login_with_microsoft.dart';
import 'package:kosta_legal/features/auth/domain/usecases/logout.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_event.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expenses_bloc.dart';
import 'package:kosta_legal/features/expenses/presentation/pages/expense_detail_page.dart';
import 'package:kosta_legal/features/expenses/presentation/pages/expenses_page.dart';
import 'package:kosta_legal/features/expenses/presentation/widgets/expense_create_sheet.dart';

import 'expenses_test_support.dart';

void main() {
  testWidgets('createOnOpen shows the create form once data is ready', (
    tester,
  ) async {
    final auth = await _pumpPage(
      tester,
      FakeExpensesRepository(),
      const ExpensesPage(createOnOpen: true),
    );
    await tester.pump();
    expect(find.byType(ExpenseCreateSheet), findsNothing);
    auth.add(const AuthCheckRequested());
    await tester.pumpAndSettle();
    expect(find.byType(ExpenseCreateSheet), findsOneWidget);
  });

  testWidgets('a moderator gets a link to the report', (tester) async {
    final auth = await _pumpPage(
      tester,
      FakeExpensesRepository(),
      const ExpensesPage(),
    );
    auth.add(const AuthCheckRequested());
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, 'Отчёт'), findsOneWidget);
    await tester.tap(find.text('За клиентов'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, 'Отчёт'), findsNothing);
  });

  testWidgets(
    'creation validates, stays open on API failure, and closes on retry',
    (tester) async {
      final repository = FakeExpensesRepository();
      repository.onCreate = (_) async => const Left(ServerFailure('not saved'));
      final auth = await _pumpPage(tester, repository, const ExpensesPage());
      auth.add(const AuthCheckRequested());
      await tester.pumpAndSettle();
      expect(find.text('Travel'), findsOneWidget);

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Создать');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Укажите сумму и описание'), findsOneWidget);
      expect(repository.creates, isEmpty);

      final fields = find.descendant(
        of: find.byType(ExpenseCreateSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), ' 12 345,50 ');
      await tester.enterText(fields.at(1), ' Cab ');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('not saved'), findsOneWidget);
      expect(find.text('Новый расход'), findsOneWidget);
      expect(repository.creates.single.amount, 12345.50);
      expect(repository.creates.single.description, 'Cab');

      repository.onCreate = null;
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(repository.creates, hasLength(2));
      expect(find.text('Новый расход'), findsNothing);
      expect(find.text('Заявка создана'), findsOneWidget);
    },
  );

  testWidgets(
    'detail deep link retries and rejection sends only a nonblank reason',
    (tester) async {
      final repository = FakeExpensesRepository()
        ..onDetail = (_) async => const Left(ServerFailure('detail offline'));
      final auth = await _pumpPage(
        tester,
        repository,
        const ExpenseDetailPage(expenseId: 'existing'),
      );
      auth.add(const AuthCheckRequested());
      await tester.pumpAndSettle();
      expect(find.text('detail offline'), findsOneWidget);

      final pending = draft.copyWith(status: ExpenseStatus.pendingApproval);
      repository.onDetail = (_) async => Right(pending);
      repository.onAction = (_, _, reason) async => Right(
        pending.copyWith(
          status: ExpenseStatus.rejected,
          rejectionReason: reason,
        ),
      );
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      expect(find.text('Travel'), findsOneWidget);

      final reject = find.widgetWithText(OutlinedButton, 'Отклонить');
      await tester.ensureVisible(reject);
      await tester.tap(reject);
      await tester.pumpAndSettle();
      final confirm = find.widgetWithText(FilledButton, 'Отклонить');
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      await tester.tap(confirm, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(repository.actions, isEmpty);
      expect(find.text('Причина отклонения'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

      await tester.enterText(find.byType(TextField), '  Missing receipt  ');
      await tester.pump();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(repository.actions.single, (
        'existing',
        ExpenseAction.reject,
        'Missing receipt',
      ));
      expect(find.text('Отказано'), findsWidgets);
    },
  );

  testWidgets('a draft is edited and then deleted from its page', (
    tester,
  ) async {
    final repository = FakeExpensesRepository();
    final auth = await _pumpPage(tester, repository, const ExpensesPage());
    auth.add(const AuthCheckRequested());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Travel'));
    await tester.pumpAndSettle();
    expect(find.byType(ExpenseDetailPage), findsOneWidget);

    final edit = find.widgetWithText(OutlinedButton, 'Изменить');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.text('Изменить расход'), findsOneWidget);
    expect(find.widgetWithText(TextField, '14000'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), 'Taxi');
    await tester.tap(find.widgetWithText(FilledButton, 'Сохранить'));
    await tester.pumpAndSettle();
    expect(find.text('Изменить расход'), findsNothing);
    expect(repository.updates.single.$1, 'existing');
    expect(repository.updates.single.$2.amount, 14000);
    expect(repository.updates.single.$2.description, 'Taxi');
    expect(find.text('Taxi'), findsWidgets);

    repository.onList = (_) async => const Right([]);
    final delete = find.widgetWithText(OutlinedButton, 'Удалить');
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Удалить'));
    await tester.pumpAndSettle();
    expect(repository.deletes, ['existing']);
    expect(find.byType(ExpenseDetailPage), findsNothing);
    expect(find.byType(ExpensesPage), findsOneWidget);
    expect(find.text('Расход удалён'), findsOneWidget);
  });

  testWidgets('returning for revision sends the comment', (tester) async {
    final pending = draft.copyWith(status: ExpenseStatus.pendingApproval);
    final repository = FakeExpensesRepository()
      ..onDetail = ((_) async => Right(pending))
      ..onAction = (_, _, _) async =>
          Right(pending.copyWith(status: ExpenseStatus.revisionRequired));
    final auth = await _pumpPage(
      tester,
      repository,
      const ExpenseDetailPage(expenseId: 'existing'),
    );
    auth.add(const AuthCheckRequested());
    await tester.pumpAndSettle();
    final revise = find.widgetWithText(OutlinedButton, 'На доработку');
    await tester.ensureVisible(revise);
    await tester.tap(revise);
    await tester.pumpAndSettle();
    expect(find.text('Вернуть на доработку'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Приложите чек');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Вернуть'));
    await tester.pumpAndSettle();
    expect(repository.actions.single, (
      'existing',
      ExpenseAction.revise,
      'Приложите чек',
    ));
  });
}

Future<AuthBloc> _pumpPage(
  WidgetTester tester,
  FakeExpensesRepository repository,
  Widget page,
) async {
  final authRepository = _FakeAuthRepository();
  final auth = AuthBloc(
    loginWithMicrosoft: LoginWithMicrosoft(authRepository),
    checkAuthStatus: CheckAuthStatus(authRepository),
    logout: Logout(authRepository),
  );
  final expenses = ExpensesBloc(repository: repository);
  addTearDown(auth.close);
  addTearDown(expenses.close);
  await tester.pumpWidget(
    MultiBlocProvider(
      providers: [
        BlocProvider.value(value: auth),
        BlocProvider.value(value: expenses),
      ],
      child: MaterialApp(home: page),
    ),
  );
  return auth;
}

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<Either<Failure, User>> checkAuthStatus() async => const Right(
    User(
      id: 1,
      email: 'user@example.test',
      displayName: 'Test',
      role: 'Партнер',
    ),
  );

  @override
  Future<Either<Failure, User>> loginWithMicrosoft() => checkAuthStatus();

  @override
  Future<Either<Failure, void>> logout() async => const Right(null);
}
