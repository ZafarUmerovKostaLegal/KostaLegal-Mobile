import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/admin/domain/admin_logic.dart';
import 'package:kosta_legal/features/admin/domain/admin_models.dart';
import 'package:kosta_legal/features/admin/presentation/bloc/admin_late_cubit.dart';
import 'package:kosta_legal/features/admin/presentation/bloc/admin_users_cubit.dart';
import 'package:kosta_legal/features/admin/presentation/bloc/user_card_cubit.dart';

import 'admin_test_support.dart';

const offline = NetworkException('Нет сети');

void main() {
  late FakeAdminRepository repository;

  setUp(() => repository = FakeAdminRepository());

  group('список сотрудников', () {
    var ownRoleChanges = 0;

    AdminUsersCubit build([AdminAccess access = mainAdminAccess]) {
      ownRoleChanges = 0;
      final cubit = AdminUsersCubit(
        repository: repository,
        access: access,
        onOwnRoleChanged: () => ownRoleChanges++,
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('загружает страницу, сводку и должности', () async {
      final cubit = build();
      await cubit.start();
      expect(cubit.state.loading, isFalse);
      expect(cubit.state.users, hasLength(5));
      expect(cubit.state.summary.archived, 1);
      expect(cubit.state.positions, contains('Counsel'));
    });

    test('ошибка должностей не мешает списку', () async {
      repository.failures['positions'] = offline;
      final cubit = build();
      await cubit.start();
      expect(cubit.state.error, isNull);
      expect(cubit.state.positions, contains('Trainee'));
    });

    test('сохраняет список при ошибке обновления', () async {
      final cubit = build();
      await cubit.load();
      repository.failures['users'] = offline;
      await cubit.load();
      expect(cubit.state.users, hasLength(5));
      expect(cubit.state.error, 'Нет сети');
    });

    test('догружает следующую страницу один раз', () async {
      repository.all = [
        for (var i = 1; i <= 30; i++) AdminUser(id: i, name: 'Сотрудник $i'),
      ];
      final cubit = build();
      await cubit.load();
      expect(cubit.state.hasMore, isTrue);
      await Future.wait([cubit.loadMore(), cubit.loadMore()]);
      expect(cubit.state.users, hasLength(30));
      expect(cubit.state.hasMore, isFalse);
      expect(repository.calls.where((c) => c.endsWith('24/24')), hasLength(1));
      await cubit.refresh();
      expect(repository.calls.last, endsWith('0/30'));
    });

    test('поиск ждёт паузу и сбрасывает страницу', () async {
      final cubit = build();
      await cubit.load();
      cubit
        ..search('ма')
        ..search('мар');
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(cubit.state.filter.query, 'мар');
      expect(cubit.state.users.single.id, lawyer.id);
      expect(
        repository.calls.where((c) => c.startsWith('users')),
        hasLength(2),
      );
    });

    test('фильтр сохраняет запрос', () async {
      final cubit = build();
      cubit.filterBy(role: 'Сотрудник', includeArchived: true);
      await pumpEventQueue();
      expect(cubit.state.users.map((u) => u.id), [2, 5, 6]);
      expect(cubit.state.filter.activeCount, 2);
    });

    test('передача главной роли обновляет права', () async {
      final cubit = build();
      await cubit.load();
      expect(await cubit.setRole(lawyer, 'Партнер'), isNull);
      expect(ownRoleChanges, 0);
      expect(cubit.state.userById(lawyer.id)?.role, 'Партнер');
      expect(await cubit.setRole(lawyer, mainAdminRole), isNull);
      expect(ownRoleChanges, 1);
      expect(cubit.state.busy, isEmpty);
    });

    test('запрещённые изменения не уходят на сервер', () async {
      final cubit = build(partnerAccess);
      await cubit.load();
      repository.calls.clear();
      expect(await cubit.setBlocked(chief, true), isNotNull);
      expect(
        await cubit.setTimeTrackingRole(newcomer, TimeTrackingRole.user),
        contains('должность'),
      );
      expect(await cubit.setPosition(lawyer, null), isNotNull);
      expect(repository.calls, isEmpty);
    });

    test('возвращает ошибку сервера и снимает занятость', () async {
      repository.failures['archive'] = const ServerException('Нельзя');
      final cubit = build();
      await cubit.load();
      expect(await cubit.setArchived(lawyer, true), 'Нельзя');
      expect(cubit.state.busy, isEmpty);
      expect(cubit.state.users, hasLength(5));
    });
  });

  group('опоздания', () {
    late FakeAttendanceRepository attendance;

    AdminLateCubit build() {
      final cubit = AdminLateCubit(
        attendance: attendance,
        repository: repository,
        now: () => testNow,
      );
      addTearDown(cubit.close);
      return cubit;
    }

    setUp(() => attendance = FakeAttendanceRepository());

    test('берёт отметки за сегодня и настройки дня', () async {
      final cubit = build();
      await cubit.load();
      expect(attendance.requestedDay, '2026-12-17');
      expect(cubit.state.report?.late, hasLength(2));
      expect(await cubit.photo('/x'), testPng);
    });

    test('работает без отчёта и настроек', () async {
      attendance
        ..dailyFailure = offline
        ..workdayFailure = offline;
      final cubit = build();
      await cubit.load();
      expect(cubit.state.error, isNull);
      expect(cubit.state.report?.late.first.minutesLate, 72);
    });

    test('показывает ошибку, но хранит прошлые данные', () async {
      final cubit = build();
      await cubit.load();
      attendance.recordsFailure = offline;
      await cubit.load();
      expect(cubit.state.error, 'Нет сети');
      expect(cubit.state.report?.total, 3);
    });
  });

  group('карточка', () {
    UserCardCubit build({int id = 2, AdminAccess access = mainAdminAccess}) {
      final cubit = UserCardCubit(
        repository: repository,
        access: access,
        userId: id,
        now: () => testNow,
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('показывает ошибку загрузки и повторяет', () async {
      repository.failures['user'] = offline;
      final cubit = build();
      await cubit.load();
      expect(cubit.state.error, 'Нет сети');
      expect(await cubit.saveCapacity(20), isNotNull);
      repository.failures.clear();
      await cubit.load();
      expect(cubit.state.user, lawyer);
      expect(cubit.state.error, isNull);
    });

    test('сохраняет инициалы и нагрузку', () async {
      final cubit = build();
      await cubit.load();
      expect(await cubit.saveInitials('ab'), contains('от 3 до 8'));
      expect(await cubit.saveInitials('abcd'), isNull);
      expect(cubit.state.user?.initials, 'ABCD');
      expect(cubit.state.user?.weeklyCapacity, 40);
      expect(await cubit.saveCapacity(37.5), isNull);
      expect(cubit.state.user?.weeklyCapacity, 37.5);
      expect(repository.calls.last, 'sync 2 37.5');
    });

    test('ставки: синхронизирует сотрудника один раз', () async {
      final cubit = build();
      await cubit.load();
      await cubit.openRates();
      await cubit.openRates();
      expect(cubit.state.rates.of(RateKind.billable), hasLength(2));
      expect(cubit.state.rates.of(RateKind.cost), [costRate]);
      expect(cubit.state.projects.loaded, isTrue);
      expect(repository.calls.where((c) => c.startsWith('sync')), hasLength(1));
    });

    test('внештатного сотрудника не синхронизирует', () async {
      final cubit = build(id: manualUser.id);
      await cubit.load();
      await cubit.openRates();
      expect(repository.calls.where((c) => c.startsWith('sync')), isEmpty);
      expect(await cubit.setManualArchived(true), isNull);
      expect(cubit.state.user?.archived, isTrue);
    });

    test('себестоимость может быть закрыта', () async {
      repository.cost = null;
      final cubit = build();
      await cubit.load();
      await cubit.loadRates();
      expect(cubit.state.rates.costHidden, isTrue);
      expect(cubit.state.rates.error, isNull);
      expect(cubit.state.rates.rates, hasLength(2));
    });

    test('ошибка себестоимости показывается', () async {
      repository.failures['cost'] = offline;
      final cubit = build();
      await cubit.load();
      await cubit.loadRates();
      expect(cubit.state.rates.error, 'Нет сети');
    });

    const next = RateDraft(
      kind: RateKind.billable,
      amount: 140,
      currency: 'USD',
      from: '2026-12-20',
    );

    Future<UserCardCubit> withRates() async {
      final cubit = build();
      await cubit.load();
      await cubit.loadRates();
      repository.calls.clear();
      return cubit;
    }

    test('новая ставка закрывает прежнюю', () async {
      final cubit = await withRates();
      expect(await cubit.saveRate(next), contains('пересекается'));
      expect(repository.calls, isEmpty);
      expect(
        await cubit.saveRate(
          next,
          closing: const RateClosing(openRate, '2026-12-19'),
        ),
        isNull,
      );
      expect(repository.calls.take(2), [
        'end r1 2026-12-19',
        'create billable 140 USD 2026-12-20..null null',
      ]);
    });

    test('при неудаче возвращает прежнюю ставку как была', () async {
      final cubit = await withRates();
      repository.failures['create'] = const ServerException('Отказ');
      expect(
        await cubit.saveRate(
          next,
          closing: const RateClosing(openRate, '2026-12-19'),
        ),
        'Отказ',
      );
      expect(repository.calls[2], 'end r1 null');
    });

    test('правка меняет ставку или начинает новый период', () async {
      final cubit = await withRates();
      const same = RateDraft(
        kind: RateKind.billable,
        amount: 125,
        currency: 'USD',
        from: '2026-01-01',
        to: '2027-01-31',
      );
      expect(await cubit.saveRate(same, editing: openRate), isNull);
      expect(
        repository.calls.first,
        'update r1 billable 125 USD 2026-01-01..2027-01-31 null',
      );
      repository.calls.clear();
      const moved = RateDraft(
        kind: RateKind.billable,
        amount: 125,
        currency: 'USD',
        from: '2026-05-01',
        to: '2027-01-31',
      );
      expect(await cubit.saveRate(moved, editing: openRate), isNull);
      expect(repository.calls.take(2), [
        'change r1 billable 125 USD 2026-05-01..2027-01-31 null',
        'end r9 2027-01-31',
      ]);
    });

    test('смена с даты и удаление', () async {
      final cubit = await withRates();
      expect(
        await cubit.changeRateFrom(projectRate, from: '2026-01-01', amount: 0),
        isNotNull,
      );
      expect(
        await cubit.changeRateFrom(
          projectRate,
          from: '2026-01-01',
          amount: 160,
        ),
        isNull,
      );
      expect(
        repository.calls.first,
        'change r2 billable 160 USD 2026-01-01..null a1',
      );
      expect(await cubit.deleteRate(projectRate), isNull);
      expect(repository.calls, contains('delete r2'));
    });

    test('проекты: добавляет, убирает и откатывает отказ', () async {
      final cubit = build();
      await cubit.load();
      expect(await cubit.addProjects(['b1']), contains('не загрузились'));
      await cubit.openProjects();
      expect(cubit.state.hours.total, 13.75);
      expect(cubit.state.projects.available.map((p) => p.id), ['a2', 'b1']);
      expect(await cubit.addProjects(['b1', 'a1']), isNull);
      expect(repository.access, ['a1', 'z1', 'b1']);
      expect(await cubit.removeProject('a1'), isNull);
      expect(cubit.state.projects.assignedIds, ['z1', 'b1']);
      repository.failures['grant'] = const ServerException('Нельзя');
      expect(await cubit.setProjectAccess(const []), 'Нельзя');
      expect(cubit.state.projects.assignedIds, ['z1', 'b1']);
      expect(cubit.state.projects.saving, isFalse);
    });

    test('без прав доступ к проектам не меняется', () async {
      final cubit = build(access: guestAccess);
      await cubit.load();
      await cubit.openProjects();
      expect(repository.calls, isNot(contains('partners')));
      expect(await cubit.addProjects(['b1']), contains('прав'));
    });

    test('перенос без доступа откатывается при ошибке', () async {
      final cubit = build();
      await cubit.load();
      await cubit.openProjects();
      expect(await cubit.setTransferWithoutAccess(true), isNull);
      expect(cubit.state.projects.canTransfer, isTrue);
      repository.failures['transfer false'] = offline;
      expect(await cubit.setTransferWithoutAccess(false), 'Нет сети');
      expect(cubit.state.projects.canTransfer, isTrue);
    });

    test('период часов переключается', () async {
      final cubit = build();
      await cubit.load();
      await cubit.openProjects();
      await cubit.movePeriod(-1);
      expect(repository.calls.last, 'hours 2026-11-01..2026-11-30');
      await cubit.showPeriod(PeriodSpan.year);
      expect(repository.calls.last, 'hours 2026-01-01..2026-12-31');
      await cubit.projectEntries('a1');
      expect(repository.calls.last, 'entries a1 2026-01-01..2026-12-31');
      repository.failures['hours'] = offline;
      await cubit.loadHours();
      expect(cubit.state.hours.error, 'Нет сети');
    });
  });
}
