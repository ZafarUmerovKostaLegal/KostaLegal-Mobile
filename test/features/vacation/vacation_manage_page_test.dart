import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/presentation/bloc/vacation_cubit.dart';
import 'package:kosta_legal/features/vacation/presentation/pages/vacation_page.dart';
import 'package:kosta_legal/features/vacation/presentation/vacation_env.dart';
import 'package:kosta_legal/features/vacation/presentation/widgets/leave_request_form.dart';

import '../../support/fake_file_device.dart';
import '../attendance/attendance_env_support.dart';
import 'vacation_test_support.dart';

final _both = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

void main() {
  late FakeVacationRepository repository;
  late FakeVacationScheduleRepository schedule;
  late FakeFileDevice device;

  setUp(() {
    repository = FakeVacationRepository();
    schedule = FakeVacationScheduleRepository();
    device = FakeFileDevice();
  });

  Future<VacationCubit> pump(
    WidgetTester tester,
    VacationViewer viewer, {
    double textScale = 1,
    Size size = const Size(1080, 2340),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final cubit = VacationCubit(
      repository: repository,
      schedule: schedule,
      attendance: FakeMarkers(),
      viewer: viewer,
      now: () => DateTime(2027, 3, 5),
    );
    addTearDown(cubit.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: VacationPage(
              env: VacationEnv(
                repository: repository,
                schedule: schedule,
                attendance: FakeMarkers(),
                device: device,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return cubit;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> reach(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).last,
      maxScrolls: 60,
    );
    await tester.pumpAndSettle();
  }

  Future<void> openStaff(WidgetTester tester) async {
    await reach(tester, find.text('Сотрудники графика'));
    await tap(tester, find.text('Сотрудники графика'));
  }

  testWidgets('сотрудник видит анализ, но не список графика', (tester) async {
    await pump(tester, employee);
    await reach(tester, find.text('Порядок предоставления отпусков'));
    expect(find.text('Анализ отпусков'), findsOneWidget);
    expect(find.text('Сотрудники графика'), findsNothing);
  });

  testWidgets('анализ отпусков открывается и ищет', (tester) async {
    repository.absences = [
      for (final (id, name) in [(1, 'Ivan Petrov'), (2, 'Anna Smirnova')])
        AbsenceDay(
          employeeId: id,
          name: name,
          date: '2027-04-05',
          kind: 'annual_vacation',
          kindCode: 1,
        ),
    ];
    await pump(tester, employee);
    await reach(tester, find.text('Анализ отпусков'));
    await tap(tester, find.text('Анализ отпусков'));
    expect(find.text('2027 год'), findsOneWidget);
    expect(find.text('рабочих дней отпуска'), findsOneWidget);
    expect(find.text('Вся компания'), findsOneWidget);
    await reach(tester, find.text('2 из 2'));
    await reach(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'anna');
    await tester.pumpAndSettle();
    await reach(tester, find.text('нет 14 непрерывных дн.'));
    expect(find.text('Технический сотрудник'), findsNothing);
  }, variant: _both);

  testWidgets('форма сотрудника без права подачи за других', (tester) async {
    await pump(tester, employee);
    await tap(tester, find.text('Запланировать отпуск'));
    expect(find.text('За сотрудника'), findsNothing);
  });

  testWidgets('заявка за сотрудника', (tester) async {
    repository.all = [
      leave(
        id: 70,
        employeeUserId: 10,
        employeeName: 'Ivan Petrov',
        from: '2027-05-03',
        to: '2027-05-04',
      ),
    ];
    final cubit = await pump(tester, partner);
    final context = tester.element(find.text('Запланировать отпуск'));
    showLeaveRequestForm(
      context,
      kind: 'annual_vacation',
      initialRange: DateTimeRange(
        start: DateTime(2027, 5, 1),
        end: DateTime(2027, 5, 10),
      ),
    ).ignore();
    await tester.pumpAndSettle();
    expect(find.textContaining('Дробный ежегодный отпуск'), findsWidgets);

    await tap(tester, find.text('За сотрудника'));
    expect(
      find.text('Выберите сотрудника, за которого подаётся заявка.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Выберите сотрудника'));
    await tap(tester, find.text('Anna Smirnova'));
    expect(repository.calls, contains('balance:2027:11'));
    await reach(tester, find.textContaining('на любое число дней'));
    expect(find.textContaining('В команде «Litigation»'), findsOneWidget);

    await reach(tester, find.text('Выберите партнёра'));
    await tap(tester, find.text('Выберите партнёра'));
    await tap(tester, find.text('Olga Partner'));
    await tap(tester, find.text('Отправить · 10 дней'));
    final draft = repository.lastDraft!;
    expect((draft.employeeUserId, draft.employeeName), (11, 'Anna Smirnova'));
    expect(
      find.text(
        'Заявка #99 за сотрудника Anna Smirnova отправлена на согласование',
      ),
      findsOneWidget,
    );
    expect(cubit.state.own, isEmpty);
  }, variant: _both);

  testWidgets('возврат к своей заявке не отправляет сотрудника', (
    tester,
  ) async {
    repository.mine = [
      leave(id: 1, employeeUserId: 20, status: LeaveStatus.declined),
    ];
    await pump(tester, partner);
    showLeaveRequestForm(
      tester.element(find.text('Запланировать отпуск')),
      kind: 'sick_leave',
      initialRange: DateTimeRange(
        start: DateTime(2027, 5, 1),
        end: DateTime(2027, 5, 2),
      ),
    ).ignore();
    await tester.pumpAndSettle();
    await tap(tester, find.text('За сотрудника'));
    await tap(tester, find.text('Выберите сотрудника'));
    await tap(tester, find.text('Anna Smirnova'));
    await tap(tester, find.text('Моя заявка'));
    await tap(tester, find.text('Отправить · 2 дня'));
    expect(repository.lastDraft!.employeeUserId, isNull);
    expect(repository.lastDraft!.employeeName, isNull);
  });

  testWidgets('список сотрудников не загрузился — можно повторить', (
    tester,
  ) async {
    schedule.failStaff = Exception('x');
    await pump(tester, officeManager);
    await tap(tester, find.text('Запланировать отпуск'));
    await tap(tester, find.text('За сотрудника'));
    expect(find.text('Не удалось загрузить сотрудников'), findsOneWidget);
    schedule.failStaff = null;
    await tap(tester, find.text('Не удалось загрузить сотрудников'));
    expect(find.text('Выберите сотрудника'), findsOneWidget);
  });

  testWidgets('все заявки, фильтр по партнёру и удаление', (tester) async {
    repository.all = [
      leave(id: 1, employeeName: 'Anna'),
      leave(
        id: 2,
        employeeName: 'Boris',
        partnerUserId: 21,
        partnerName: 'Alex Partner',
        status: LeaveStatus.approved,
      ),
    ];
    await pump(tester, partner);
    await tap(tester, find.text('Входящие'));
    await tap(tester, find.text('Все заявки'));
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);

    await tap(tester, find.byTooltip('Фильтры'));
    await tap(tester, find.text('Alex Partner').last);
    await tap(tester, find.text('Показать'));
    expect(find.text('#1'), findsNothing);

    await tap(tester, find.text('#2'));
    await reach(tester, find.text('Удалить заявку'));
    await tap(tester, find.text('Удалить заявку'));
    expect(find.textContaining('безвозвратно'), findsOneWidget);
    await tap(tester, find.text('Удалить').last);
    expect(repository.calls, contains('delete:2'));
    expect(find.text('Заявка #2 удалена'), findsOneWidget);
    expect(find.text('Ход согласования'), findsNothing);
  }, variant: _both);

  testWidgets('заявление заявки открывается в PDF', (tester) async {
    repository.mine = [leave(id: 4)];
    await pump(tester, employee);
    await tap(tester, find.text('Заявки'));
    await tap(tester, find.text('#4'));
    expect(find.text('Удалить заявку'), findsNothing);
    await reach(tester, find.text('Заявление в PDF'));
    await tap(tester, find.text('Заявление в PDF'));
    expect(repository.calls, contains('pdf:4'));
    expect(find.text('Страницы PDF'), findsOneWidget);
    expect(find.text('Заявление #4.pdf'), findsOneWidget);
  });

  testWidgets('заявка, поданная за другого, показывает его имя', (
    tester,
  ) async {
    repository.mine = [
      leave(
        id: 4,
        employeeUserId: 11,
        employeeName: 'Anna Smirnova',
        filedByUserId: 30,
      ),
    ];
    await pump(tester, officeManager);
    expect(find.text('Запланированных отсутствий пока нет'), findsOneWidget);
    await tap(tester, find.text('Заявки'));
    expect(find.text('Anna Smirnova'), findsOneWidget);
  });

  testWidgets('сотрудники графика: скрыть и вернуть', (tester) async {
    await pump(tester, officeManager);
    await openStaff(tester);
    expect(schedule.calls, contains('sync:2027'));
    expect(find.text('Litigation · 2'), findsOneWidget);
    expect(find.text('Без команды · 1'), findsOneWidget);
    await tap(tester, find.byTooltip('Скрыть для всех').first);
    expect(schedule.calls, contains('hidden:2:true'));
    expect(find.text('Скрытые для всех · 1'), findsOneWidget);
    await tap(tester, find.byTooltip('Вернуть в график'));
    expect(schedule.calls, contains('hidden:2:false'));
    expect(find.text('Скрытые для всех · 1'), findsNothing);
    await tap(tester, find.byTooltip('Год графика'));
    await tap(tester, find.text('2028'));
    expect(schedule.calls, contains('sync:2028'));
  }, variant: _both);

  testWidgets('карточка: подписанное заявление', (tester) async {
    device.files = const [(path: '/s.pdf', name: 's.pdf', size: 100)];
    await pump(tester, officeManager);
    await openStaff(tester);
    await tap(tester, find.text('Anna Smirnova'));
    expect(find.text('Всего 2 дня'), findsOneWidget);
    await reach(tester, find.text('Загрузить подписанный'));
    await tap(tester, find.text('Загрузить подписанный'));
    await tap(tester, find.text('Загрузить'));
    expect(schedule.calls, contains('upload:2:7:s.pdf'));
    expect(find.text('Подписано'), findsOneWidget);
    await tap(tester, find.text('Открыть PDF'));
    expect(schedule.calls, contains('application:2:7'));
    expect(find.text('Страницы PDF'), findsOneWidget);
  }, variant: _both);

  testWidgets('карточка: файл не PDF и слишком большой', (tester) async {
    await pump(tester, officeManager);
    await openStaff(tester);
    await tap(tester, find.text('Anna Smirnova'));
    await reach(tester, find.text('Загрузить подписанный'));
    await tap(tester, find.text('Загрузить подписанный'));
    expect(find.text('Нужен файл в формате PDF'), findsOneWidget);
    device.files = const [
      (path: '/s.pdf', name: 's.pdf', size: 26 * 1024 * 1024),
    ];
    await tap(tester, find.text('Загрузить подписанный'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(schedule.calls.where((call) => call.startsWith('upload')), isEmpty);
  });

  testWidgets('карточка: связь, день и удаление из графика', (tester) async {
    await pump(tester, officeManager);
    await openStaff(tester);
    await tap(tester, find.text('Anna Smirnova'));
    await tap(tester, find.text('Пользователь #11'));
    await tap(tester, find.text('Boris Lee'));
    expect(schedule.calls, contains('link:2:12'));

    await reach(tester, find.byTooltip('Удалить 1 марта'));
    await tap(tester, find.byTooltip('Удалить 1 марта'));
    await tap(tester, find.text('Удалить').last);
    expect(schedule.calls, contains('day:51'));
    expect(find.byTooltip('Удалить 1 марта'), findsNothing);

    schedule.calls.clear();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await reach(tester, find.text('Удалить из графика'));
    await tap(tester, find.text('Удалить из графика'));
    await tap(tester, find.text('Удалить').last);
    expect(schedule.calls, contains('remove:2'));
    expect(find.text('Сотрудники графика'), findsOneWidget);
    expect(schedule.calls, contains('people:2027'));
    expect(schedule.calls, isNot(contains('sync:2027')));
  }, variant: _both);

  for (final page in ['Анализ отпусков', 'Сотрудники графика']) {
    testWidgets('$page: узкий экран и крупный текст', (tester) async {
      repository.absences = [
        for (final id in [1, 2])
          AbsenceDay(
            employeeId: id,
            name: 'x',
            date: '2027-04-05',
            kind: 'sick_leave',
            kindCode: 2,
          ),
      ];
      await pump(
        tester,
        officeManager,
        textScale: 1.6,
        size: const Size(960, 1920),
      );
      await reach(tester, find.text(page));
      await tap(tester, find.text(page));
      if (page == 'Сотрудники графика') {
        await tap(tester, find.text('Anna Smirnova'));
      }
      for (var step = 0; step < 12; step++) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -400));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
