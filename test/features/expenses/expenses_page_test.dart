import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/core/widgets/adaptive_controls.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/domain/repositories/auth_repository.dart';
import 'package:kosta_legal/features/auth/domain/usecases/check_auth_status.dart';
import 'package:kosta_legal/features/auth/domain/usecases/login_with_microsoft.dart';
import 'package:kosta_legal/features/auth/domain/usecases/logout.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_event.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense_sections.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expenses_bloc.dart';
import 'package:kosta_legal/features/expenses/presentation/pages/expense_detail_page.dart';
import 'package:kosta_legal/features/expenses/presentation/pages/expenses_page.dart';
import 'package:kosta_legal/features/expenses/presentation/widgets/expense_form_sheet.dart';

import '../../support/fake_file_device.dart';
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
    expect(find.byType(ExpenseFormSheet), findsNothing);
    auth.add(const AuthCheckRequested());
    await tester.pumpAndSettle();
    expect(find.byType(ExpenseFormSheet), findsOneWidget);
  });

  testWidgets('own dates and an author narrow the list', (tester) async {
    final repository = FakeExpensesRepository()
      ..staff = const [ExpensePerson(id: 9, name: 'Анна Петрова')];
    final auth = await _pumpPage(tester, repository, const ExpensesPage());
    auth.add(const AuthCheckRequested());
    await tester.pumpAndSettle();
    expect(find.text('Все 4'), findsOneWidget);
    await tester.tap(find.byTooltip('Фильтры'));
    await tester.pumpAndSettle();
    expect(find.text('Свои даты'), findsOneWidget);
    expect(find.text('Все партнёры'), findsNothing);
    await tester.ensureVisible(find.text('Все авторы'));
    await tester.tap(find.text('Все авторы'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Анна Петрова'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Показать'));
    await tester.pumpAndSettle();
    expect(find.text('Автор: Анна Петрова'), findsOneWidget);
    expect(repository.queries.last.authorUserId, 9);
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
    await tester.tap(find.byTooltip('Раздел расходов'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('За клиентов'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, 'Отчёт'), findsNothing);
  });

  testWidgets(
    'creation shows what is missing, survives a refusal and closes on retry',
    (tester) async {
      final repository = FakeExpensesRepository();
      repository.onCreate = (_) async => const Left(ServerFailure('not saved'));
      final auth = await _pumpPage(tester, repository, const ExpensesPage());
      auth.add(const AuthCheckRequested());
      await tester.pumpAndSettle();
      expect(find.text('Travel'), findsOneWidget);

      await tester.tap(find.byType(AppFab));
      await tester.pumpAndSettle();
      final draftButton = _inForm(find.text('Черновик'));
      await tester.tap(draftButton);
      await tester.pumpAndSettle();
      expect(find.text('Выберите тип расхода'), findsOneWidget);
      expect(find.text('Укажите сумму больше 0'), findsOneWidget);
      expect(repository.creates, isEmpty);

      await _choose(tester, 'Выберите тип', 'Транспорт');
      await tester.enterText(_field('Например: такси'), ' Cab ');
      await tester.enterText(_field('0'), ' 12 345,50 ');
      await _choose(
        tester,
        'Выберите способ оплаты',
        'Наличные / личная карта',
      );
      await tester.enterText(_field('0000 0000 0000 0000'), '8600123456789012');
      await tester.pump();
      expect(find.text('8600 1234 5678 9012'), findsOneWidget);
      await tester.tap(draftButton);
      await tester.pumpAndSettle();
      expect(find.text('not saved'), findsOneWidget);
      expect(find.text('Новый расход'), findsOneWidget);
      final sent = repository.creates.single;
      expect(sent.amount, 12345.50);
      expect(sent.description, 'Cab');
      expect(sent.exchangeRate, 12000);
      expect(sent.expenseType, 'transport');
      expect(sent.reimbursementCardNumber, '8600123456789012');

      repository.onCreate = null;
      await tester.tap(draftButton);
      await tester.pumpAndSettle();
      expect(repository.creates, hasLength(2));
      expect(find.text('Новый расход'), findsNothing);
      expect(find.text('Черновик сохранён'), findsOneWidget);
    },
    variant: _platforms,
  );

  testWidgets('a partner expense asks for a category and a person', (
    tester,
  ) async {
    final repository = FakeExpensesRepository()
      ..people = const [ExpensePerson(id: 7, name: 'Анна')];
    final auth = await _pumpPage(
      tester,
      repository,
      const ExpensesPage(section: ExpenseSection.partners),
    );
    auth.add(const AuthCheckRequested());
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppFab));
    await tester.pumpAndSettle();
    expect(find.text('Записать расход'), findsOneWidget);
    expect(_inForm(find.text('Черновик')), findsNothing);
    expect(find.text('Возмещаемый клиентом'), findsNothing);
    await _choose(tester, 'Выберите категорию', 'Заправка');
    await _choose(tester, 'Не указан', 'Анна');
    expect(find.text('Анна'), findsOneWidget);
  });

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
    await tester.enterText(_field('Например: такси'), 'Taxi');
    await _choose(tester, 'Выберите тип', 'Транспорт');
    await _choose(tester, 'Выберите способ оплаты', 'Перечисление');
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

  testWidgets('the card shows details, files and history', (tester) async {
    final paid = Expense(
      id: 'existing',
      amount: 24000,
      currency: 'UZS',
      status: ExpenseStatus.approved,
      description: 'Travel',
      createdByUserId: 5,
      authorName: 'Иван',
      expenseType: 'client_expense',
      paymentMethod: 'cash',
      projectId: 'p',
      equivalentAmount: 2,
      exchangeRate: 12000,
      reimbursementCardNumber: '8600123456789012',
      attachments: const [
        ExpenseAttachment(
          id: 'a1',
          name: 'check.jpg',
          size: 2048,
          kind: ExpenseFileKind.receipt,
        ),
      ],
      history: [
        ExpenseStatusChange(
          status: ExpenseStatus.approved,
          userId: 1,
          comment: 'Согласовано',
          at: DateTime(2026, 12, 1, 9, 5),
        ),
      ],
    );
    final repository = FakeExpensesRepository()
      ..projectList = const [
        ExpenseProjectOption(id: 'p', name: 'Суд', client: 'Альфа'),
      ]
      ..onDetail = (_) async => Right(paid);
    final device = FakeFileDevice();
    final auth = await _pumpPage(
      tester,
      repository,
      ExpenseDetailPage(expenseId: 'existing', device: device),
    );
    auth.add(const AuthCheckRequested());
    await tester.pumpAndSettle();
    expect(find.text('За клиента'), findsOneWidget);
    expect(find.text('Суд · Альфа'), findsOneWidget);
    Future<void> show(Finder finder) => tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await show(find.text('8600 1234 5678 9012'));
    await show(find.text('01.12.2026, 09:05 · Вы'));
    expect(find.text('Согласовано'), findsOneWidget);

    await show(find.text('Согласовано'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('check.jpg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('check.jpg'));
    await tester.pumpAndSettle();
    expect(find.text('Страницы PDF'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Прикрепить квитанцию'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Фото из галереи'));
    await tester.pumpAndSettle();
    expect(repository.uploads, [
      ('existing', 'scan.jpg', ExpenseFileKind.receipt),
    ]);

    await tester.tap(find.byTooltip('Удалить файл'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Удалить').last);
    await tester.pumpAndSettle();
    expect(repository.removedFiles, [('existing', 'a1')]);
  }, variant: _platforms);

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

final _platforms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

Finder _inForm(Finder finder) =>
    find.descendant(of: find.byType(ExpenseFormSheet), matching: finder);

Finder _field(String hint) => find.byWidgetPredicate(
  (w) =>
      w is TextField &&
      (hint == '0'
          ? w.decoration?.hintText == hint
          : (w.decoration?.hintText ?? '').startsWith(hint)),
);

Future<void> _choose(WidgetTester tester, String field, String option) async {
  final target = _inForm(find.text(field)).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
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
