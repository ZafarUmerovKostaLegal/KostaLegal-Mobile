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
import 'package:kosta_legal/features/expenses/domain/entities/expense_sections.dart';
import 'package:kosta_legal/features/expenses/domain/expense_permissions.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expenses_bloc.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expenses_event.dart';
import 'package:kosta_legal/features/expenses/presentation/bloc/expenses_state.dart';
import 'package:kosta_legal/features/expenses/presentation/pages/expenses_page.dart';

import 'expenses_test_support.dart';

const _cardOffice = Expense(
  id: 'card',
  amount: 500,
  currency: 'UZS',
  status: ExpenseStatus.approved,
  description: 'Канцелярия',
  paymentMethod: 'card',
  expenseType: 'purchase',
);

const _cardClient = Expense(
  id: 'card-client',
  amount: 700,
  currency: 'UZS',
  status: ExpenseStatus.approved,
  description: 'Пошлина клиента',
  paymentMethod: 'card',
  expenseType: 'client_expense',
);

const _cash = Expense(
  id: 'cash',
  amount: 300,
  currency: 'UZS',
  status: ExpenseStatus.paid,
  description: 'Такси',
  paymentMethod: 'cash',
  expenseType: 'transport',
);

void main() {
  group('extended filters', () {
    const anna = ExpensePerson(id: 5, name: 'Анна');
    final filters = ExpenseFilters(
      dates: (DateTime(2026, 2, 1), DateTime(2026, 2, 28)),
      author: anna,
      partner: const ExpensePerson(id: 6, name: 'Борис'),
      sort: ExpenseSort.expenseDate,
    );

    test('own dates win over the preset and people go to the query', () {
      final query = filters.query(ExpenseSection.partners);
      expect((query.dateFrom, query.dateTo), ('2026-02-01', '2026-02-28'));
      expect((query.authorUserId, query.partnerUserId), (5, 6));
      expect(query.sortBy, 'expenseDate');
      expect(filters.activeCount, 4);
      expect(filters.query(ExpenseSection.company).partnerUserId, isNull);
      expect(filters.forSection(ExpenseSection.company).partner, isNull);
    });

    test('vendor payment queue asks for reimbursable approved rows', () {
      final query = const ExpenseFilters().query(
        ExpenseSection.clients,
        status: awaitingPaymentStatus,
      );
      expect(query.status, 'approved');
      expect((query.awaitingPayment, query.isReimbursable), (true, true));
    });
  });

  test('status text tells who is waiting for money', () {
    Expense expense(ExpenseStatus status, String method, [String? type]) =>
        Expense(
          id: '1',
          amount: 1,
          currency: 'UZS',
          status: status,
          description: '',
          paymentMethod: method,
          expenseType: type,
        );
    final own = expense(ExpenseStatus.approved, 'cash');
    expect(expenseStatusText(own), 'Ожидает компенсацию');
    expect(expenseActionText(own, ExpenseAction.pay), 'Возместить');
    expect(expenseStatusText(expense(ExpenseStatus.paid, 'cash')), 'Возмещено');
    final vendor = expense(ExpenseStatus.approved, 'transfer');
    expect(expenseStatusText(vendor), 'Ожидает оплаты');
    expect(expenseActionText(vendor, ExpenseAction.pay), 'Оплатить');
    expect(
      expenseStatusText(
        expense(ExpenseStatus.approved, 'cash', 'partner_expense'),
      ),
      'Одобрено',
    );
  });

  group('запросы разделов повторяют веб', () {
    final now = DateTime(2026, 12, 10);

    test('компания, карта, партнёры, клиенты, согласование', () {
      const f = ExpenseFilters(search: ' такси ');
      final company = f.query(ExpenseSection.company, status: 'paid', now: now);
      expect(company.scopeMode, 'company');
      expect(company.status, 'paid');
      expect(company.q, 'такси');
      expect(company.expenseType, isNull);

      final card = f.query(ExpenseSection.corporateCard, now: now);
      expect(card.paymentMethod, 'card');
      expect(card.excludeExpenseType, 'client_expense');

      final partners = f
          .copyWith(category: 'partner_fuel')
          .query(ExpenseSection.partners, now: now);
      expect(partners.scopeMode, 'partner');
      expect(partners.expenseType, 'partner_expense');
      expect(partners.expenseSubtype, 'partner_fuel');

      final clients = f.query(ExpenseSection.clients, now: now);
      expect(clients.expenseType, 'client_expense');

      final approvals = f.query(ExpenseSection.approvals, status: 'paid');
      expect(approvals.status, 'pending_approval');
      expect(approvals.scopeMode, isNull);
    });

    test('периоды дают границы дат включительно', () {
      String q(ExpensePeriod p) {
        final query = ExpenseFilters(
          period: p,
        ).query(ExpenseSection.company, now: now);
        return '${query.dateFrom}..${query.dateTo}';
      }

      expect(q(ExpensePeriod.month), '2026-12-01..2026-12-10');
      expect(q(ExpensePeriod.prevMonth), '2026-11-01..2026-11-30');
      expect(q(ExpensePeriod.week), '2026-12-07..2026-12-10');
      expect(q(ExpensePeriod.quarter), '2026-10-01..2026-12-10');
      expect(q(ExpensePeriod.all), 'null..null');
    });

    test('фильтры чужого раздела сбрасываются при переходе', () {
      const f = ExpenseFilters(
        type: 'client_expense',
        category: 'partner_air',
        reimbursable: true,
      );
      final card = f.forSection(ExpenseSection.corporateCard);
      expect(card.type, isNull);
      expect(card.category, isNull);
      expect(card.reimbursable, isTrue);
      expect(f.forSection(ExpenseSection.partners).category, 'partner_air');
    });

    test('доступ к согласованию и кассе', () {
      expect(ExpenseAccess.visibleSections('Сотрудник', 'Associate'), [
        ExpenseSection.company,
        ExpenseSection.clients,
      ]);
      expect(ExpenseAccess.visibleSections('Офис менеджер', null), [
        ExpenseSection.company,
        ExpenseSection.corporateCard,
        ExpenseSection.partners,
        ExpenseSection.clients,
        ExpenseSection.approvals,
      ]);
      expect(ExpenseAccess.canViewShared('IT отдел', null), isTrue);
      expect(ExpenseAccess.canViewShared(null, null), isFalse);
      expect(
        ExpenseAccess.canSeeCompanyExpenses('Сотрудник', null, 'u@x.test'),
        isFalse,
      );
      expect(
        ExpenseAccess.canSeeCompanyExpenses(
          'Сотрудник',
          null,
          ' OIdrisova@kostalegal.com',
        ),
        isTrue,
      );
      expect(
        ExpenseAccess.visibleSections('Администратор', null),
        contains(ExpenseSection.approvals),
      );
      expect(
        ExpenseAccess.visibleSections('Администратор', null),
        isNot(contains(ExpenseSection.cash)),
      );
      expect(ExpenseAccess.canSeeCash('Сотрудник', 'Partner'), isTrue);
      expect(ExpenseAccess.canSeeCash('Сотрудник', 'IT specialist'), isTrue);
      expect(ExpenseAccess.canSeeCash('Главный администратор', null), isTrue);
    });
  });

  group('bloc', () {
    late FakeExpensesRepository repository;
    late ExpensesBloc bloc;

    setUp(() {
      repository = FakeExpensesRepository()
        ..onList = (_) async => const Right([_cardOffice, _cardClient, _cash]);
      bloc = ExpensesBloc(repository: repository);
    });
    tearDown(() => bloc.close());

    Future<ExpensesReady> settle(ExpensesEvent event) {
      final next = bloc.stream
          .where((s) => s is ExpensesReady && !s.refreshing)
          .cast<ExpensesReady>()
          .first;
      bloc.add(event);
      return next.timeout(const Duration(seconds: 3));
    }

    test('карта офиса уходит из «Компании» в свой раздел', () async {
      final company = await settle(
        const ExpensesStarted(authUserId: 1, role: 'Юрист'),
      );
      expect(company.items.map((e) => e.id), ['card-client', 'cash']);
      expect(company.total, 2);
      expect(company.approvalsCount, isNull);
      expect(repository.countQueries, isEmpty);

      final card = await settle(
        const ExpensesSectionChanged(ExpenseSection.corporateCard),
      );
      expect(card.items.map((e) => e.id), ['card']);
      expect(repository.queries.last.paymentMethod, 'card');
    });

    test(
      'сотрудник без раздела карты видит свои расходы в «Компании»',
      () async {
        final company = await settle(
          const ExpensesStarted(
            authUserId: 1,
            role: 'Сотрудник',
            section: ExpenseSection.corporateCard,
          ),
        );
        expect(company.section, ExpenseSection.company);
        expect(company.items.map((e) => e.id), ['card', 'card-client', 'cash']);
        expect(company.total, 3);
      },
    );

    test('партнёр видит счётчик согласования и кассу', () async {
      repository.onCash = (search) async => Right(
        CashLedger(
          balance: 1500000,
          balanceSet: true,
          history: [
            CashMovement(
              id: 1,
              kind: CashKind.expense,
              amount: 20000,
              balanceAfter: 1500000,
              note: search ?? 'Вода',
            ),
          ],
        ),
      );
      final ready = await settle(
        const ExpensesStarted(
          authUserId: 1,
          role: 'Партнер',
          section: ExpenseSection.cash,
        ),
      );
      final withCount = ready.approvalsCount != null
          ? ready
          : await bloc.stream
                .where((s) => s is ExpensesReady && s.approvalsCount != null)
                .cast<ExpensesReady>()
                .first;
      expect(withCount.section, ExpenseSection.cash);
      expect(withCount.cash?.balance, 1500000);
      expect(withCount.approvalsCount, 4);
      expect(withCount.sections, contains(ExpenseSection.cash));
    });

    test('раздел без доступа по ссылке открывает «Компанию»', () async {
      final ready = await settle(
        const ExpensesStarted(
          authUserId: 1,
          role: 'Сотрудник',
          section: ExpenseSection.cash,
        ),
      );
      expect(ready.section, ExpenseSection.company);
    });
  });

  testWidgets('разделы, фильтры и касса на экране', (tester) async {
    tester.view
      ..physicalSize = const Size(1400, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = FakeExpensesRepository()
      ..onList = ((_) async => const Right([_cash]))
      ..onCash = (_) async => const Right(
        CashLedger(
          balance: 2500000,
          balanceSet: true,
          history: [
            CashMovement(
              id: 1,
              kind: CashKind.topup,
              amount: 1000000,
              balanceAfter: 2500000,
              note: 'Пополнение из банка',
            ),
          ],
        ),
      );
    final authRepository = _PartnerAuth();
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
        child: const MaterialApp(home: ExpensesPage()),
      ),
    );
    auth.add(const AuthCheckRequested());
    await tester.pumpAndSettle();

    expect(find.text('Расходы компании'), findsOneWidget);
    expect(find.text('Такси'), findsOneWidget);
    expect(find.text('1 заявка'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);

    await tester.tap(find.byTooltip('Фильтры'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Этот месяц'));
    await tester.tap(find.text('Показать'));
    await tester.pumpAndSettle();
    expect(repository.queries.last.dateFrom, isNotNull);
    expect(find.widgetWithText(InputChip, 'Этот месяц'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(InputChip, 'Этот месяц'),
        matching: find.byIcon(Icons.clear),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.queries.last.dateFrom, isNull);

    expect(
      tester.getCenter(find.byTooltip('Раздел расходов')).dy,
      tester.getCenter(find.byType(TextField)).dy,
    );
    await tester.tap(find.byTooltip('Раздел расходов'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Касса'));
    await tester.pumpAndSettle();
    expect(find.text('Остаток в кассе'), findsOneWidget);
    expect(find.text('2 500 000 UZS'), findsOneWidget);
    expect(find.text('Пополнение из банка'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });
}

class _PartnerAuth implements AuthRepository {
  @override
  Future<Either<Failure, User>> checkAuthStatus() async => const Right(
    User(
      id: 1,
      email: 'partner@example.test',
      displayName: 'Партнёр',
      role: 'Партнер',
    ),
  );

  @override
  Future<Either<Failure, User>> loginWithMicrosoft() => checkAuthStatus();

  @override
  Future<Either<Failure, void>> logout() async => const Right(null);
}
