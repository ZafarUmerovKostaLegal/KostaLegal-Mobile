import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/router/section_page.dart';
import 'package:kosta_legal/core/shell/shell_header_inset.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/core/widgets/floating_nav_bar.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/domain/repositories/vacation_repository.dart';
import 'package:kosta_legal/features/vacation/presentation/bloc/vacation_cubit.dart';
import 'package:kosta_legal/features/vacation/presentation/pages/vacation_page.dart';
import 'package:kosta_legal/features/vacation/presentation/vacation_env.dart';

import '../../support/fake_file_device.dart';
import '../attendance/attendance_env_support.dart';
import 'vacation_test_support.dart';

DateTime _now() => DateTime(2027, 3, 5);

Future<VacationCubit> _pump(
  WidgetTester tester,
  FakeVacationRepository repo,
  VacationViewer viewer, {
  bool createOnOpen = false,
  Size size = const Size(1080, 2340),
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final cubit = VacationCubit(
    repository: repo,
    schedule: FakeVacationScheduleRepository(),
    attendance: FakeMarkers(),
    viewer: viewer,
    now: _now,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: brightness == Brightness.dark ? AppTheme.dark : AppTheme.light,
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
              repository: repo,
              schedule: FakeVacationScheduleRepository(),
              attendance: FakeMarkers(),
              device: FakeFileDevice(),
            ),
            createOnOpen: createOnOpen,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return cubit;
}

void main() {
  testWidgets('createOnOpen сразу открывает форму заявки один раз', (
    tester,
  ) async {
    final cubit = await _pump(
      tester,
      FakeVacationRepository(),
      employee,
      createOnOpen: true,
    );
    expect(find.byType(BottomSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    await cubit.refresh();
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  group('VacationCubit', () {
    test('сотрудник не грузит входящие', () async {
      final repo = FakeVacationRepository()..mine = [leave()];
      final cubit = VacationCubit(
        repository: repo,
        schedule: FakeVacationScheduleRepository(),
        attendance: FakeMarkers(),
        viewer: employee,
        now: _now,
      );
      await cubit.start();
      expect(cubit.state.load, VacationLoad.ready);
      expect(cubit.state.tabs, isNot(contains(VacationTab.inbox)));
      expect(repo.calls, isNot(contains('requests:toDecide')));
      expect(cubit.state.minePending, 1);
    });

    test('ошибка загрузки моих заявок — экран ошибки', () async {
      final repo = FakeVacationRepository()..failMine = StateError('boom');
      final cubit = VacationCubit(
        repository: repo,
        schedule: FakeVacationScheduleRepository(),
        attendance: FakeMarkers(),
        viewer: employee,
        now: _now,
      );
      await cubit.start();
      expect(cubit.state.load, VacationLoad.failure);
      expect(cubit.state.error, 'Что-то пошло не так. Попробуйте ещё раз.');
    });

    test('партнёр утверждает — заявка уходит управляющему', () async {
      final repo = FakeVacationRepository()..inbox = [leave(id: 7)];
      final cubit = VacationCubit(
        repository: repo,
        schedule: FakeVacationScheduleRepository(),
        attendance: FakeMarkers(),
        viewer: partner,
        now: _now,
      );
      await cubit.start();
      expect(cubit.state.awaitingMe, hasLength(1));
      await cubit.approve(cubit.state.inbox.first, reason: 'ok');
      expect(repo.calls, contains('approve:7:ok'));
      expect(cubit.state.inbox.first.status, LeaveStatus.pendingFinal);
      expect(cubit.state.awaitingMe, isEmpty);
    });

    test('смена года перезагружает баланс и график', () async {
      final repo = FakeVacationRepository();
      final cubit = VacationCubit(
        repository: repo,
        schedule: FakeVacationScheduleRepository(),
        attendance: FakeMarkers(),
        viewer: employee,
        now: _now,
      );
      await cubit.start();
      await cubit.changeYear(2028);
      expect(repo.calls, containsAll(['balance:2028', 'absences:2028']));
      expect(cubit.state.year, 2028);
    });
  });

  testWidgets('главная: остаток, заявки и переход в календарь', (tester) async {
    final repo = FakeVacationRepository()
      ..mine = [
        leave(
          status: LeaveStatus.approved,
          from: '2027-03-10',
          to: '2027-03-23',
        ),
      ]
      ..absences = const [
        AbsenceDay(
          employeeId: 3,
          name: 'Anna Smirnova',
          date: '2027-03-05',
          kind: 'sick_leave',
          kindCode: 2,
        ),
      ];
    await _pump(tester, repo, employee);

    expect(find.text('Доступно на 2027 год'), findsOneWidget);
    expect(find.text('Запланировать отпуск'), findsOneWidget);
    expect(find.text('через 5 дн.'), findsOneWidget);
    expect(find.text('Сегодня нет на месте 1 коллеги'), findsOneWidget);
    expect(find.text('Входящие'), findsNothing);

    await tester.tap(find.text('Календарь'));
    await tester.pumpAndSettle();
    expect(find.text('Март 2027'), findsOneWidget);
    expect(find.text('Anna Smirnova'), findsOneWidget);

    await tester.tap(find.text('5').first);
    await tester.pumpAndSettle();
    expect(find.text('5 марта 2027'), findsOneWidget);
    expect(find.text('Нет на месте: 1 человек'), findsOneWidget);
  });

  testWidgets('входящие: утвердить с комментарием', (tester) async {
    final repo = FakeVacationRepository()
      ..inbox = [leave(id: 7, employeeUserId: 11, employeeName: 'Petr Ivanov')];
    await _pump(tester, repo, partner);

    expect(find.text('1 заявка ждёт вашего решения'), findsOneWidget);
    await tester.tap(find.text('Входящие'));
    await tester.pumpAndSettle();
    expect(find.text('Petr Ivanov'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Утвердить'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Хорошего отдыха');
    await tester.tap(find.widgetWithText(FilledButton, 'Утвердить').last);
    await tester.pumpAndSettle();

    expect(repo.calls, contains('approve:7:Хорошего отдыха'));
    expect(find.text('Заявка утверждена'), findsOneWidget);
  });

  testWidgets('новая заявка: проверка остатка и отправка', (tester) async {
    final repo = FakeVacationRepository()
      ..mine = [leave(status: LeaveStatus.declined)];
    await _pump(tester, repo, employee);

    await tester.tap(find.text('Запланировать отпуск'));
    await tester.pumpAndSettle();
    expect(find.text('Вид отсутствия'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Olga Partner'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Olga Partner'), findsOneWidget);

    await tester.tap(find.text('Отправить на согласование'));
    await tester.pumpAndSettle();
    expect(find.text('Укажите дату начала и окончания.'), findsOneWidget);
    expect(repo.lastDraft, isNull);
  });

  testWidgets('карточка заявки: отозвать', (tester) async {
    final repo = FakeVacationRepository()..mine = [leave(id: 4)];
    await _pump(tester, repo, employee);

    await tester.tap(find.text('Заявки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('#4'));
    await tester.pumpAndSettle();
    expect(find.text('Ход согласования'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Отозвать заявку'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Отозвать заявку'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Отозвать'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('withdraw:4'));
    expect(find.text('Отменено'), findsWidgets);
  });

  testWidgets('нижняя панель: вкладки по роли и бейджи', (tester) async {
    final repo = FakeVacationRepository()
      ..mine = [
        leave(id: 4, employeeUserId: 20),
        leave(id: 5, employeeUserId: 11, filedByUserId: 20),
      ]
      ..inbox = [
        leave(id: 7, employeeUserId: 11),
        leave(id: 8, employeeUserId: 12),
      ];
    await _pump(tester, repo, partner);
    final bar = tester.widget<FloatingNavBar>(find.byType(FloatingNavBar));
    expect(
      [for (final item in bar.items) (item.label, item.badgeCount)],
      [('Отпуск', 0), ('Календарь', 0), ('Входящие', 2), ('Заявки', 1)],
    );
    expect(bar.selectedIndex, 0);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('поворот экрана меняет нижнюю панель на боковую и обратно', (
    tester,
  ) async {
    await _pump(tester, FakeVacationRepository(), employee);
    expect(find.byType(FloatingNavBar), findsOneWidget);

    tester.view.physicalSize = const Size(2340, 1080);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(FloatingNavBar), findsNothing);
    await tester.tap(find.text('Календарь'));
    await tester.pumpAndSettle();
    expect(find.text('Март 2027'), findsOneWidget);

    tester.view.physicalSize = const Size(1080, 2340);
    await tester.pumpAndSettle();
    expect(find.byType(FloatingNavBar), findsOneWidget);
    expect(find.text('Март 2027'), findsOneWidget);
  });

  testWidgets('кнопка «Новая заявка» есть в календаре и заявках', (
    tester,
  ) async {
    await _pump(tester, FakeVacationRepository(), partner);
    expect(find.byTooltip('Новая заявка'), findsNothing);
    await tester.tap(find.text('Входящие'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Новая заявка'), findsNothing);
    for (final tab in ['Календарь', 'Заявки']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Новая заявка'));
      await tester.pumpAndSettle();
      expect(find.text('Вид отсутствия'), findsOneWidget);
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('календарь: стрелки переходят через границу года', (
    tester,
  ) async {
    final repo = FakeVacationRepository();
    final cubit = await _pump(tester, repo, employee);
    await tester.tap(find.text('Календарь'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byTooltip('Предыдущий месяц'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Декабрь 2026'), findsOneWidget);
    expect(cubit.state.year, 2026);
    await tester.tap(find.byTooltip('Следующий месяц'));
    await tester.pumpAndSettle();
    expect(find.text('Январь 2027'), findsOneWidget);
    expect(repo.calls, contains('absences:2026'));
  });

  testWidgets('календарь: выбор месяца и года в окне', (tester) async {
    final repo = FakeVacationRepository();
    final cubit = await _pump(tester, repo, employee);
    await tester.tap(find.text('Календарь'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Март 2027'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Следующий год'));
    await tester.pumpAndSettle();
    expect(find.text('2028'), findsOneWidget);
    await tester.tap(find.text('Август'));
    await tester.pumpAndSettle();
    expect(find.text('Август 2028'), findsOneWidget);
    expect(cubit.state.year, 2028);
    expect(repo.calls, contains('absences:2028'));

    await tester.tap(find.text('Август 2028'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Август 2028'), findsOneWidget);
  });

  testWidgets('заявки: поиск и фильтр по статусу', (tester) async {
    final repo = FakeVacationRepository()
      ..mine = [leave(id: 4), leave(id: 5, status: LeaveStatus.approved)];
    await _pump(tester, repo, employee);
    await tester.tap(find.text('Заявки'));
    await tester.pumpAndSettle();
    expect(find.text('#4'), findsOneWidget);
    expect(find.text('#5'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('Утверждено 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Утверждено 1'));
    await tester.pumpAndSettle();
    expect(find.text('#4'), findsNothing);
    expect(find.text('#5'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('Все 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Все 2'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '#4');
    await tester.pumpAndSettle();
    expect(find.text('#5'), findsNothing);
  });

  for (final (name, size) in [
    ('узкий экран', const Size(960, 1920)),
    ('альбомный экран', const Size(1920, 960)),
  ]) {
    testWidgets('$name, крупный текст, тёмная тема: без переполнений', (
      tester,
    ) async {
      final repo = FakeVacationRepository()
        ..mine = [leave(id: 4)]
        ..inbox = [
          leave(
            id: 7,
            employeeUserId: 11,
            employeeName: 'Константин Константинопольский-Вознесенский',
          ),
        ]
        ..absences = const [
          AbsenceDay(
            employeeId: 3,
            name: 'Константин Константинопольский-Вознесенский',
            date: '2027-03-05',
            kind: 'annual_vacation',
            kindCode: 1,
          ),
        ];
      final cubit = await _pump(
        tester,
        repo,
        partner,
        size: size,
        textScale: 1.6,
        brightness: Brightness.dark,
      );
      for (final tab in VacationTab.values) {
        cubit.selectTab(tab);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$tab');
      }
      cubit.selectTab(VacationTab.calendar);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Март 2027'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('индикатор загрузки идёт по самому верхнему краю экрана', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final repo = _GatedVacationRepository();
    final cubit = VacationCubit(
      repository: repo,
      schedule: FakeVacationScheduleRepository(),
      attendance: FakeMarkers(),
      viewer: employee,
      now: _now,
    );
    final innerNav = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ShellHeaderInset(
          height: 105,
          statusBar: 40,
          child: Stack(
            children: [
              Positioned.fill(
                child: Navigator(
                  key: innerNav,
                  onGenerateRoute: (_) => MaterialPageRoute<void>(
                    builder: (_) => PageSurface(
                      child: BlocProvider.value(
                        value: cubit,
                        child: VacationPage(
                          env: VacationEnv(
                            repository: repo,
                            schedule: FakeVacationScheduleRepository(),
                            attendance: FakeMarkers(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 105,
                child: ColoredBox(color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final line = find.byType(LinearProgressIndicator);
    expect(line, findsNothing);

    final card = find.text('Доступно на 2027 год');
    final before = tester.getTopLeft(card);

    final gate = repo.gate = Completer<void>();
    unawaited(cubit.refresh());
    expect(cubit.state.refreshing, isTrue);
    await tester.pump();
    await tester.pump();

    expect(line, findsOneWidget);
    final indicator = tester.widget<LinearProgressIndicator>(line);
    expect(indicator.minHeight, 3);
    expect(indicator.backgroundColor, Colors.transparent);
    expect(tester.getTopLeft(line), Offset.zero);
    expect(tester.getSize(line).width, 360);
    expect(tester.getTopLeft(card), before);

    innerNav.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const SizedBox()),
    );
    await tester.pumpAndSettle();
    expect(line, findsNothing);

    innerNav.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(line, findsOneWidget);

    repo.gate = null;
    gate.complete();
    await tester.pumpAndSettle();
    expect(line, findsNothing);
  });
}

class _GatedVacationRepository extends FakeVacationRepository {
  Completer<void>? gate;

  @override
  Future<List<LeaveRequest>> fetchRequests(LeaveScope scope) async {
    final g = gate;
    if (g != null) await g.future;
    return super.fetchRequests(scope);
  }
}
