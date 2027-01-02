import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_schedule_models.dart';
import 'package:kosta_legal/features/vacation/presentation/bloc/vacation_analytics_cubit.dart';
import 'package:kosta_legal/features/vacation/presentation/bloc/vacation_cubit.dart';
import 'package:kosta_legal/features/vacation/presentation/bloc/vacation_person_cubit.dart';
import 'package:kosta_legal/features/vacation/presentation/bloc/vacation_staff_cubit.dart';

import '../attendance/attendance_env_support.dart';
import 'vacation_test_support.dart';

const _denied = ServerException('Нет прав');

void main() {
  late FakeVacationRepository repository;
  late FakeVacationScheduleRepository schedule;

  setUp(() {
    repository = FakeVacationRepository();
    schedule = FakeVacationScheduleRepository();
  });

  VacationCubit vacation(VacationViewer viewer) {
    final cubit = VacationCubit(
      repository: repository,
      schedule: schedule,
      attendance: FakeMarkers(),
      viewer: viewer,
      now: () => DateTime(2027, 3, 5),
    );
    addTearDown(cubit.close);
    return cubit;
  }

  group('VacationCubit', () {
    test('чужие заявки, поданные мной, не считаются моими', () async {
      repository.mine = [
        leave(id: 1),
        leave(id: 2, employeeUserId: 11, filedByUserId: 10),
      ];
      final cubit = vacation(employee);
      await cubit.start();
      expect(cubit.state.mine, hasLength(2));
      expect(cubit.state.own.map((request) => request.id), [1]);
      expect(cubit.state.minePending, 1);
    });

    test('все заявки грузятся по требованию и обновляются', () async {
      repository.all = [leave(id: 1), leave(id: 2)];
      final cubit = vacation(partner);
      await cubit.start();
      expect(cubit.state.all, isNull);
      expect(repository.calls, isNot(contains('requests:all')));
      repository.failAll = const ServerException('сеть');
      await cubit.loadAll();
      expect(cubit.state.allError, 'сеть');
      repository.failAll = null;
      await cubit.loadAll();
      expect(cubit.state.allError, isNull);
      expect(cubit.state.all, hasLength(2));
      repository.all = [leave(id: 3)];
      await cubit.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.all!.single.id, 3);
    });

    test('сотрудник не запрашивает все заявки', () async {
      final cubit = vacation(employee);
      await cubit.start();
      await cubit.loadAll();
      expect(repository.calls, isNot(contains('requests:all')));
    });

    test('удаление убирает заявку, ошибка оставляет', () async {
      repository.mine = [leave(id: 4, status: LeaveStatus.declined)];
      final cubit = vacation(employee);
      await cubit.start();
      repository.failDelete = const ServerException('нельзя');
      expect(await cubit.delete(cubit.state.mine.single), isFalse);
      expect(cubit.state.message, 'нельзя');
      expect(cubit.state.mine, hasLength(1));
      repository.failDelete = null;
      expect(await cubit.delete(cubit.state.mine.single), isTrue);
      expect(cubit.state.mine, isEmpty);
      expect(cubit.state.busyIds, isEmpty);
    });

    test('список сотрудников зависит от прав', () async {
      await vacation(officeManager).staff();
      expect(schedule.calls.last, 'staff:2027:true:30');
      await vacation(
        const VacationViewer(
          id: 40,
          email: '',
          name: '',
          role: 'Бухгалтер',
          permissions: {'vacation_can_manage_schedule': true},
        ),
      ).staff();
      expect(schedule.calls.last, 'staff:2027:false:40');
    });

    test('остаток выбранного сотрудника не берётся из своего', () async {
      final cubit = vacation(partner);
      await cubit.start();
      repository.calls.clear();
      await cubit.balanceFor(2027);
      expect(repository.calls, isEmpty);
      await cubit.balanceFor(2027, employeeId: 11);
      expect(repository.calls, ['balance:2027:11']);
    });

    test('пересечение: свои команды и команды сотрудника', () async {
      repository.all = [
        leave(
          employeeUserId: 11,
          employeeName: 'Anna Smirnova',
          from: '2027-05-01',
          to: '2027-05-05',
        ),
      ];
      final cubit = vacation(partner);
      expect(
        await cubit.overlapWarning('2027-05-04', '2027-05-10'),
        contains('Anna Smirnova'),
      );
      expect(schedule.calls, contains('myTeams'));
      expect(schedule.calls, isNot(contains('teams')));
      expect(
        await cubit.overlapWarning('2027-05-04', '2027-05-10', employeeId: 11),
        isNull,
      );
      expect(schedule.calls, contains('teams'));
    });

    test('ошибка проверки пересечений не мешает заявке', () async {
      schedule.failTeams = _denied;
      expect(
        await vacation(
          officeManager,
        ).overlapWarning('2027-05-04', '2027-05-10', employeeId: 11),
        isNull,
      );
    });
  });

  group('VacationAnalyticsCubit', () {
    VacationAnalyticsCubit build() {
      final cubit = VacationAnalyticsCubit(
        repository: repository,
        schedule: schedule,
        year: 2027,
        today: '2027-03-05',
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('скрытые не входят в отчёт', () async {
      schedule.roster = const RosterHidden(userIds: {11});
      final cubit = build();
      await cubit.load();
      expect(cubit.state.report!.employees.map((row) => row.name), [
        'Ivan Petrov',
        'Технический сотрудник',
      ]);
    });

    test('без доступа к командам отчёт остаётся', () async {
      schedule.failTeams = _denied;
      repository.failAll = _denied;
      final cubit = build();
      await cubit.load();
      expect(cubit.state.teamsMissing, isTrue);
      expect(cubit.state.error, isNull);
      expect(cubit.state.report!.teamCount, 0);
    });

    test('смена года и ошибка графика', () async {
      final cubit = build();
      await cubit.load(2028);
      expect(cubit.state.year, 2028);
      expect(repository.calls, contains('absences:2028'));
      schedule.failPeople = _denied;
      await cubit.load();
      expect(cubit.state.error, 'Нет прав');
      expect(cubit.state.report, isNotNull);
      expect(cubit.state.loading, isFalse);
    });
  });

  group('VacationStaffCubit', () {
    VacationStaffCubit build() {
      final cubit = VacationStaffCubit(schedule: schedule, year: 2027);
      addTearDown(cubit.close);
      return cubit;
    }

    test('сначала добавляет новых, потом читает список', () async {
      final cubit = build();
      await cubit.load();
      expect(schedule.calls.first, 'sync:2027');
      expect(schedule.calls, contains('people:2027'));
      expect(cubit.state.people, hasLength(3));
      schedule.calls.clear();
      await cubit.load(sync: false);
      expect(schedule.calls, isNot(contains('sync:2027')));
    });

    test('ошибка добавления не прячет список', () async {
      schedule.failSync = _denied;
      final cubit = build();
      await cubit.load();
      expect(cubit.state.people, hasLength(3));
      expect(cubit.state.syncError, 'Нет прав');
      expect(cubit.state.error, isNull);
    });

    test('скрыть и вернуть', () async {
      final cubit = build();
      await cubit.load();
      final anna = cubit.state.people[1];
      await cubit.setHidden(anna, hidden: true);
      expect(cubit.state.hiddenPeople, [anna]);
      expect(cubit.state.visible, isNot(contains(anna)));
      await cubit.setHidden(anna, hidden: false);
      expect(cubit.state.hiddenPeople, isEmpty);
      schedule.failWrite = _denied;
      await cubit.setHidden(anna, hidden: true);
      expect(cubit.state.hiddenPeople, isEmpty);
      expect(cubit.state.message!.text, 'Нет прав');
      expect(cubit.state.busy, isEmpty);
    });
  });

  group('VacationPersonCubit', () {
    Future<VacationPersonCubit> build() async {
      final cubit = VacationPersonCubit(
        schedule: schedule,
        attendance: FakeMarkers(),
        personId: 2,
        year: 2027,
      );
      addTearDown(cubit.close);
      await cubit.load();
      return cubit;
    }

    test('ошибка карточки', () async {
      schedule.failCard = _denied;
      final cubit = await build();
      expect(cubit.state.error, 'Нет прав');
      expect(cubit.state.card, isNull);
    });

    test('день, связь и запись меняют график', () async {
      final cubit = await build();
      await cubit.removeDay(51);
      expect(cubit.state.card!.days.single.id, 52);
      expect(cubit.state.changed, isTrue);
      await cubit.link(const StaffOption(userId: 12, name: 'Boris'));
      expect(cubit.state.card!.person.authUserId, 12);
      await cubit.link(null);
      expect(cubit.state.card!.person.authUserId, isNull);
      await cubit.removeEntry(cubit.state.entries.single);
      expect(cubit.state.entries, isEmpty);
      expect(
        schedule.calls,
        containsAll(['day:51', 'link:2:12', 'link:2:null', 'removeEntry:61']),
      );
    });

    test('документы не считаются изменением графика', () async {
      final cubit = await build();
      await cubit.removeFile(
        cubit.state.entries.single,
        const EntryFile(id: 71, name: ''),
      );
      expect(cubit.state.entries.single.files, isEmpty);
      await cubit.uploadSigned(
        cubit.state.card!.documents.single,
        path: '/a.pdf',
        name: 'a.pdf',
      );
      expect(cubit.state.card!.documents.single.signed, isTrue);
      expect(cubit.state.changed, isFalse);
    });

    test('ошибка изменения оставляет данные', () async {
      final cubit = await build();
      schedule.failWrite = _denied;
      await cubit.removePerson();
      expect(cubit.state.removed, isFalse);
      expect(cubit.state.changed, isFalse);
      expect(cubit.state.busy, isFalse);
      expect(cubit.state.message!.text, 'Нет прав');
      schedule.failWrite = null;
      await cubit.removePerson();
      expect(cubit.state.removed, isTrue);
    });
  });
}
