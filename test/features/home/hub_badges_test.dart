import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Left, Right;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_models.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_repository.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense.dart';
import 'package:kosta_legal/features/expenses/domain/entities/expense_sections.dart';
import 'package:kosta_legal/features/expenses/domain/repositories/expenses_repository.dart';
import 'package:kosta_legal/features/home/data/hub_badges_repository_impl.dart';
import 'package:kosta_legal/features/home/data/hub_tile_order_store.dart';
import 'package:kosta_legal/features/home/domain/hub_badges.dart';
import 'package:kosta_legal/features/home/model/hub_tile.dart';
import 'package:kosta_legal/features/home/presentation/hub_badge_routes.dart';
import 'package:kosta_legal/features/home/presentation/hub_badges_cubit.dart';
import 'package:kosta_legal/features/home/presentation/widgets/home_nav_tiles.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_unread_controller.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_admin_repositories.dart';
import 'package:kosta_legal/features/todo/domain/todo_models.dart';
import 'package:kosta_legal/features/todo/domain/todo_repository.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/domain/repositories/vacation_repository.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const employee = User(
  id: 1,
  email: 'employee@example.test',
  displayName: 'Employee',
  role: 'Сотрудник',
);
const boss = User(
  id: 2,
  email: 'admin@example.test',
  displayName: 'Boss',
  role: 'Главный администратор',
  timeTrackingRole: 'manager',
);
const payer = User(
  id: 3,
  email: 'tester@kostalegal.com',
  displayName: 'Payer',
  role: 'Сотрудник',
);

class _Expenses extends Fake implements ExpensesRepository {
  final queries = <ExpensesListQuery>[];
  Failure? failure;

  @override
  Future<Either<Failure, ExpensesListResult>> listPage(
    ExpensesListQuery query,
  ) async {
    queries.add(query);
    if (failure case final failure?) return Left(failure);
    return Right(
      ExpensesListResult(
        items: const [],
        total: query.awaitingReimbursement ? 7 : 3,
      ),
    );
  }
}

class _Letters extends Fake implements CorrRepository {
  final queries = <Map<String, String>>[];
  bool broken = false;

  @override
  Future<CorrPage> list(Map<String, String> query) async {
    queries.add(query);
    if (broken) throw Exception('list');
    return CorrPage(total: query['direction'] == 'incoming' ? 2 : 1);
  }

  @override
  Future<CorrStats> stats() async =>
      const CorrStats(outgoingPending: 0, incomingNew: 5);
}

class _Reports extends Fake implements TtReportsRepository {
  @override
  Future<List<TtPendingReport>> listPending() async => const [];
}

class _Leaves extends Fake implements VacationRepository {
  @override
  Future<LeaveBadge> fetchBadge() async => const LeaveBadge(minePending: 4);
}

class _Boards extends Fake implements TodoRepository {
  @override
  Future<List<TodoInvite>> invites() async => const [
    TodoInvite(
      id: 1,
      boardId: 1,
      boardTitle: 'A',
      role: 'editor',
      status: 'pending',
    ),
    TodoInvite(
      id: 2,
      boardId: 2,
      boardTitle: 'B',
      role: 'editor',
      status: 'accepted',
    ),
  ];
}

class _Badges implements HubBadgesRepository {
  final loads = <HubBadgeKind>[];
  final failing = <HubBadgeKind>{};
  int count = 1;
  Completer<void>? gate;

  @override
  Set<HubBadgeKind> kindsFor(User user) => {
    HubBadgeKind.expenses,
    HubBadgeKind.todo,
  };

  @override
  Future<HubBadge> load(HubBadgeKind kind, User user) async {
    loads.add(kind);
    await gate?.future;
    if (failing.contains(kind)) throw Exception('offline');
    return kind == HubBadgeKind.todo
        ? invitesBadge(count)
        : expensesBadge(confirmer: true, payouts: count, approvals: 120);
  }
}

class _NoUnread extends ChangeNotifier implements ChatUnreadController {
  @override
  int get total => 0;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('rules', () {
    test('formats large numbers and picks destinations', () {
      expect(hubBadgeText(99), '99');
      expect(hubBadgeText(100), '99+');
      expect(leavesBadge(toDecide: 2, mine: 5).count, 2);
      expect(
        leavesBadge(toDecide: 0, mine: 5).target,
        HubBadgeTarget.ownLeaves,
      );
      expect(leavesBadge(toDecide: 0, mine: 0).isEmpty, isTrue);
      expect(
        lettersBadge(outgoing: 1, incoming: 4).target,
        HubBadgeTarget.outgoingLetters,
      );
      expect(
        lettersBadge(outgoing: 0, incoming: 4).target,
        HubBadgeTarget.incomingLetters,
      );
    });

    test('a moderator sees approvals, a payer sees payouts first', () {
      final moderator = expensesBadge(
        confirmer: false,
        payouts: 0,
        approvals: 3,
      );
      expect((moderator.count, moderator.info), (3, 0));
      expect(moderator.target, isNull);
      final confirmer = expensesBadge(
        confirmer: true,
        payouts: 7,
        approvals: 3,
      );
      expect((confirmer.count, confirmer.info), (7, 3));
      expect(confirmer.target, HubBadgeTarget.expensePayouts);
    });

    test('targets lead to existing sections', () {
      for (final target in HubBadgeTarget.values) {
        final uri = Uri.parse(hubBadgePath(target));
        expect(uri.queryParameters, isNotEmpty);
        expect([
          AppRoutes.timeTracking,
          AppRoutes.expenses,
          AppRoutes.correspondence,
          AppRoutes.vacationSchedule,
          AppRoutes.todo,
        ], contains(uri.path));
      }
    });
  });

  group('repository', () {
    late _Expenses expenses;
    late _Letters letters;
    late HubBadgesRepositoryImpl repository;

    setUp(() {
      expenses = _Expenses();
      letters = _Letters();
      repository = HubBadgesRepositoryImpl(
        reports: _Reports(),
        expenses: expenses,
        letters: letters,
        leaves: _Leaves(),
        boards: _Boards(),
      );
    });

    test('tracks only what the role may see', () {
      expect(repository.kindsFor(employee), {
        HubBadgeKind.vacation,
        HubBadgeKind.todo,
      });
      expect(repository.kindsFor(boss), HubBadgeKind.values.toSet());
      expect(repository.kindsFor(payer), contains(HubBadgeKind.expenses));
    });

    test('asks the payout queue only for the payer', () async {
      final badge = await repository.load(HubBadgeKind.expenses, payer);
      expect((badge.count, badge.info), (7, 3));
      expect(expenses.queries.first.status, 'approved');
      expect(expenses.queries.first.paymentMethod, 'cash');
      expect(expenses.queries.first.limit, 1);

      expenses.queries.clear();
      final moderator = await repository.load(HubBadgeKind.expenses, boss);
      expect(moderator.count, 3);
      expect(expenses.queries.single.status, 'pending_approval');
    });

    test('reports a failed expenses request', () async {
      expenses.failure = const ServerFailure('Нет сети');
      await expectLater(
        repository.load(HubBadgeKind.expenses, boss),
        throwsA(anything),
      );
    });

    test('counts letters assigned to the partner', () async {
      final badge = await repository.load(HubBadgeKind.correspondence, boss);
      expect(badge.count, 3);
      expect(letters.queries.map((q) => q['partnerUserId']), ['2', '2']);
      letters.broken = true;
      final fallback = await repository.load(HubBadgeKind.correspondence, boss);
      expect(fallback.count, 5);
      expect(fallback.target, HubBadgeTarget.incomingLetters);
    });

    test('counts leaves and pending invites', () async {
      expect((await repository.load(HubBadgeKind.vacation, boss)).count, 4);
      expect((await repository.load(HubBadgeKind.todo, boss)).count, 1);
    });
  });

  group('cubit', () {
    test('keeps the last number when one request fails', () async {
      final repository = _Badges();
      final cubit = HubBadgesCubit(repository);
      addTearDown(cubit.close);
      cubit.bind(employee);
      await pumpEventQueue();
      expect(cubit.state[HubBadgeKind.todo]?.count, 1);
      repository
        ..count = 2
        ..failing.add(HubBadgeKind.todo);
      await cubit.refresh();
      expect(cubit.state[HubBadgeKind.todo]?.count, 1);
      expect(cubit.state[HubBadgeKind.expenses]?.count, 2);
      repository
        ..count = 0
        ..failing.clear();
      await cubit.refresh();
      expect(cubit.state.keys, [HubBadgeKind.expenses]);
    });

    test('drops numbers of the previous user', () async {
      final repository = _Badges();
      final cubit = HubBadgesCubit(repository);
      addTearDown(cubit.close);
      cubit.bind(employee);
      await pumpEventQueue();
      cubit.bind(null);
      expect(cubit.state, isEmpty);
      final before = repository.loads.length;
      await cubit.refresh();
      expect(repository.loads, hasLength(before));
      cubit.bind(employee);
      await pumpEventQueue();
      expect(cubit.state, isNotEmpty);
    });

    test('reloads on a push and joins parallel requests', () async {
      final repository = _Badges()..gate = Completer();
      final pushes = StreamController<void>.broadcast();
      addTearDown(pushes.close);
      final cubit = HubBadgesCubit(repository, changes: pushes.stream);
      addTearDown(cubit.close);
      cubit.bind(employee);
      pushes
        ..add(null)
        ..add(null);
      await pumpEventQueue();
      expect(repository.loads, hasLength(2));
      repository.gate!.complete();
      await pumpEventQueue();
      expect(repository.loads, hasLength(4));
    });
  });

  testWidgets(
    'tiles show counters and open the matching place',
    (tester) async {
      tester.view
        ..physicalSize = const Size(1200, 3000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final order = HubTileOrderStore(await SharedPreferences.getInstance());
      final cubit = HubBadgesCubit(_Badges());
      addTearDown(cubit.close);
      cubit.bind(employee);
      cubit.pause();
      final opened = <String>[];
      await tester.pumpWidget(
        ChangeNotifierProvider<ChatUnreadController>(
          create: (_) => _NoUnread(),
          child: BlocProvider.value(
            value: cubit,
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) => ListView(
                    children: [
                      HomeNavTiles(
                        tiles: buildHubTiles(employee),
                        tileOrder: order,
                        onOpen: (tile) =>
                            opened.add(hubTilePath(context, tile)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('99+'), findsOneWidget);
      expect(find.bySemanticsLabel('1 приглашений на доски'), findsOneWidget);
      await tester.tap(find.text('Расходы'));
      await tester.tap(find.text('Legal Hub'));
      expect(opened, [AppRoutes.expensesPayouts, AppRoutes.legalHub]);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
