import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kosta_legal/features/auth/presentation/bloc/auth_state.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/expense_permissions.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/timesheet_project_option.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_expense_journal.dart';
import 'package:kosta_legal/features/time_tracking/presentation/panels/tt_expenses_tab.dart';

import '../expenses/expenses_test_support.dart';
import 'fake_time_tracking_repository.dart';

class _Auth extends Cubit<AuthState> implements AuthBloc {
  _Auth()
    : super(
        const AuthAuthenticated(
          User(id: 7, email: 'u@example.test', displayName: 'U'),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Expense _e(
  String id, {
  ExpenseStatus status = ExpenseStatus.pendingApproval,
  int author = 7,
  String payment = 'transfer',
  DateTime? date,
  String projectId = 'p1',
}) => Expense(
  id: id,
  amount: 1200000,
  currency: 'UZS',
  status: status,
  description: 'Такси $id',
  createdByUserId: author,
  paymentMethod: payment,
  expenseType: 'client_expense',
  projectId: projectId,
  equivalentAmount: 100,
  exchangeRate: 12000,
  date: date ?? DateTime(2026, 12, 9),
);

const _employee = ExpenseViewer(id: 7, role: 'Юрист');
const _partner = ExpenseViewer(id: 2, role: 'Партнер');
const _confirmer = ExpenseViewer(
  id: 3,
  email: 'aakhmadjonov@kostalegal.com',
  role: 'Юрист',
);

void main() {
  group('права на действия с расходом', () {
    test('сотрудник не может одобрять и оплачивать', () {
      expect(allowedExpenseActions(_e('1', author: 9), _employee), isEmpty);
      expect(
        allowedExpenseActions(
          _e('1', author: 9, status: ExpenseStatus.approved),
          _employee,
        ),
        isEmpty,
      );
    });

    test('автор отправляет черновик и отзывает заявку', () {
      expect(
        allowedExpenseActions(_e('1', status: ExpenseStatus.draft), _employee),
        [ExpenseAction.submit, ExpenseAction.withdraw],
      );
      expect(allowedExpenseActions(_e('1'), _employee), [
        ExpenseAction.withdraw,
      ]);
      expect(
        allowedExpenseActions(_e('1', status: ExpenseStatus.paid), _employee),
        isEmpty,
      );
    });

    test('офис-менеджер отправляет свой черновик, но не отзывает', () {
      const office = ExpenseViewer(id: 7, role: 'Офис-менеджер');
      expect(
        allowedExpenseActions(_e('1', status: ExpenseStatus.draft), office),
        [ExpenseAction.submit],
      );
      expect(allowedExpenseActions(_e('1'), office), isEmpty);
      expect(allowedExpenseActions(_e('1', author: 9), office), isEmpty);
    });

    test('партнёр согласует чужую, но не свою', () {
      expect(allowedExpenseActions(_e('1'), _partner), [
        ExpenseAction.approve,
        ExpenseAction.reject,
        ExpenseAction.revise,
      ]);
      final own = _e('1', author: 2);
      expect(allowedExpenseActions(own, _partner), [ExpenseAction.withdraw]);
      expect(showOwnPendingModerationHint(own, _partner), isTrue);
    });

    test('оплата личных средств — подтверждающий или модератор', () {
      final cash = _e(
        '1',
        author: 9,
        status: ExpenseStatus.approved,
        payment: 'cash',
      );
      expect(allowedExpenseActions(cash, _confirmer), [ExpenseAction.pay]);
      final transfer = _e('2', author: 9, status: ExpenseStatus.approved);
      expect(allowedExpenseActions(transfer, _confirmer), isEmpty);
      expect(allowedExpenseActions(transfer, _partner), [
        ExpenseAction.pay,
        ExpenseAction.unapprove,
      ]);
    });

    test('оплату отменяет тот, кто может её подтвердить', () {
      final cash = _e(
        '1',
        author: 9,
        status: ExpenseStatus.paid,
        payment: 'cash',
      );
      final transfer = _e('2', author: 9, status: ExpenseStatus.paid);
      final own = _e('3', author: 2, status: ExpenseStatus.paid);
      expect(allowedExpenseActions(cash, _confirmer), [ExpenseAction.unpay]);
      expect(allowedExpenseActions(transfer, _confirmer), isEmpty);
      expect(allowedExpenseActions(transfer, _partner), [ExpenseAction.unpay]);
      expect(allowedExpenseActions(own, _partner), isEmpty);
    });

    test('правят черновик и доработку только автор и модератор', () {
      for (final status in ExpenseStatus.values) {
        final editable =
            status == ExpenseStatus.draft ||
            status == ExpenseStatus.revisionRequired;
        final foreign = _e('1', author: 9, status: status);
        expect(canEditExpense(_e('1', status: status), _employee), editable);
        expect(canEditExpense(foreign, _partner), editable);
        expect(canEditExpense(foreign, _employee), isFalse);
      }
    });

    test('удаление зависит от роли и статуса', () {
      const admin = ExpenseViewer(id: 5, role: 'Администратор');
      const office = ExpenseViewer(id: 7, role: 'Офис-менеджер');
      final paid = _e('1', status: ExpenseStatus.paid);
      final draft = _e('1', status: ExpenseStatus.draft);
      expect(canDeleteExpense(paid, admin), isTrue);
      expect(canDeleteExpense(paid, _partner), isFalse);
      expect(canDeleteExpense(_e('1'), _partner), isTrue);
      expect(canDeleteExpense(paid, _employee), isFalse);
      expect(canDeleteExpense(_e('1'), _employee), isTrue);
      expect(
        canDeleteExpense(_e('1', status: ExpenseStatus.approved), _employee),
        isFalse,
      );
      expect(canDeleteExpense(_e('1', author: 9), _employee), isFalse);
      expect(canDeleteExpense(draft, office), isTrue);
      expect(canDeleteExpense(_e('1'), office), isFalse);
    });
  });

  group('журнал', () {
    test('сумма в валюте проекта и группировка по неделям', () {
      final a = journalAmountOf(_e('1'), 'USD');
      expect(a.amount, 100);
      expect(a.paidInUzs, 1200000);
      expect(journalAmountOf(_e('1'), 'UZS').amount, 1200000);

      final weeks = groupJournalByWeek([
        _e('1', date: DateTime(2026, 12, 9)),
        _e('2', status: ExpenseStatus.approved, date: DateTime(2026, 12, 7)),
        _e('3', status: ExpenseStatus.approved, date: DateTime(2026, 12, 2)),
      ], 'USD');
      expect(weeks, hasLength(2));
      expect(weeks.first.monday, DateTime(2026, 12, 7));
      expect(weeks.first.total, 200);
      expect(weeks.first.status, JournalStatus.pending);
      expect(weeks.last.status, JournalStatus.approved);
    });

    test('пересчёт в UZS и проверка формы', () {
      expect(
        computeAmountUzs(currency: 'USD', amount: 10, uzsPerUsd: 12000),
        120000,
      );
      expect(
        computeAmountUzs(
          currency: 'EUR',
          amount: 9,
          uzsPerUsd: 12000,
          foreignPerUsd: 0.9,
        ),
        120000,
      );
      final errors = validateClientExpense(
        const ClientExpenseDraft(
          description: '',
          amount: '0',
          currency: 'UZS',
          paymentMethod: 'cash',
          cardNumber: '8600 1234',
          categoryId: null,
          categoriesCount: 2,
          attachments: 0,
          rates: CbuRates(uzsPerUsd: 12000),
        ),
        forSubmit: true,
      );
      expect(
        errors.keys,
        containsAll([
          'description',
          'amount',
          'card',
          'attachments',
          'category',
        ]),
      );
      expect(
        validateClientExpense(
          const ClientExpenseDraft(
            description: 'Такси',
            amount: '50000',
            currency: 'UZS',
            paymentMethod: 'transfer',
            cardNumber: '',
            categoryId: null,
            categoriesCount: 0,
            attachments: 0,
            rates: CbuRates(uzsPerUsd: 12000),
          ),
          forSubmit: false,
        ),
        isEmpty,
      );
    });
  });

  testWidgets('вкладка показывает журнал только выбранного проекта', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(420, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tracking = FakeTimeTrackingRepository()
      ..projects = const [
        TimesheetProjectOption(
          id: 'p1',
          name: 'Аудит',
          clientName: 'Acme',
          clientId: 'c1',
        ),
        TimesheetProjectOption(
          id: 'p2',
          name: 'Закрытый',
          clientName: 'Acme',
          clientId: 'c1',
          isClosed: true,
        ),
      ];
    final expenses = FakeExpensesRepository()
      ..onList = (q) async => Right([_e('1'), _e('x', projectId: 'other')]);

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<AuthBloc>(
          create: (_) => _Auth(),
          child: Scaffold(
            body: TtExpensesTab(expenses: expenses, tracking: tracking),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Журнал по проекту'), findsOneWidget);
    expect(find.text('Аудит (Acme)'), findsWidgets);
    expect(expenses.queries.last.projectId, 'p1');
    expect(find.text('Такси 1'), findsOneWidget);
    expect(find.text('Такси x'), findsNothing);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(find.byTooltip('Добавить расход'), findsOneWidget);
  });

  testWidgets('без проектов — пустое состояние, кнопка неактивна', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<AuthBloc>(
          create: (_) => _Auth(),
          child: Scaffold(
            body: TtExpensesTab(
              expenses: FakeExpensesRepository(),
              tracking: FakeTimeTrackingRepository(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Нет проекта для журнала'), findsOneWidget);
    final add = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(add.onPressed, isNull);
  });
}
