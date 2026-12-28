import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/files/file_device.dart';
import 'package:kosta_legal/core/files/file_preview_page.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_logic.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_models.dart';
import 'package:kosta_legal/features/legal_hub/presentation/bloc/hub_cubit.dart';
import 'package:kosta_legal/features/legal_hub/presentation/pages/legal_hub_page.dart';

import '../../support/fake_file_device.dart';
import 'hub_test_support.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  late FakeHubRepository repository;
  late FakeFileDevice device;

  setUp(() {
    repository = FakeHubRepository();
    device = FakeFileDevice();
  });

  Future<void> open(
    WidgetTester tester, {
    User? user,
    Size size = const Size(360, 780),
    double scale = 1,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider(
          key: UniqueKey(),
          create: (_) =>
              HubCubit(repository: repository, user: user ?? hubUser()),
          child: LegalHubPage(repository: repository, device: device),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    final variant = TargetPlatformVariant.only(platform);

    testWidgets('a project moves into a new folder and to the archive', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, find.text('Проекты'));
      await tap(tester, find.byTooltip('Действия с проектом'));
      await tap(tester, find.text('Переместить в папку'));
      await tap(tester, find.text('Новая папка').last);
      await tester.enterText(find.byType(TextField).last, 'Суды');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Создать'));
      expect(repository.layoutRow.folders.single.projectIds, ['p1']);
      expect(find.textContaining('Суды'), findsOneWidget);
      await tap(tester, find.textContaining('Суды'));
      expect(find.text('Сделка Альфа'), findsNothing);
      await tap(tester, find.textContaining('Суды'));
      await tap(tester, find.byTooltip('Действия с проектом'));
      await tap(tester, find.text('В архив'));
      expect(repository.layoutRow.archived, {'p1'});
      expect(find.text('В папке пока нет проектов'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('hub-projects-archive')));
      expect(find.text('Сделка Альфа'), findsOneWidget);
      await tap(tester, find.byTooltip('Действия с папкой'));
      await tap(tester, find.text('Удалить папку'));
      await tap(tester, find.text('Удалить'));
      expect(repository.layoutRow.folders, isEmpty);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('own columns are added and removed', (tester) async {
      repository.columnRows = [...hubColumns, (id: 'c-1', label: 'Старая')];
      await open(tester);
      await tap(tester, find.byTooltip('Колонки доски'));
      await tap(tester, find.text('Добавить колонку'));
      await tester.enterText(find.byType(TextField).last, 'Суд');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Добавить'));
      await tester.drag(find.text('В работе').last, const Offset(0, -600));
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Удалить колонку').first);
      await tap(tester, find.text('Сохранить'));
      expect(repository.columnRows.last.label, 'Суд');
      expect(repository.columnRows, hasLength(hubColumns.length + 1));
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a colleague has tasks and statistics', (tester) async {
      repository
        ..add(hubTask('Поздняя', assignees: const [boris], due: hubDay(-3)))
        ..add(hubTask('Готовая', assignees: const [boris], column: 'done'));
      await open(tester, scale: 1.3);
      await tap(tester, find.text('Команда'));
      await tap(tester, find.byKey(const ValueKey('hub-member-t1-8')));
      expect(find.text('Задача Поздняя'), findsOneWidget);
      await tap(tester, find.text('Статистика'));
      expect(find.text('По статусам'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Задача Поздняя'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Задача Готовая'), findsNothing);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('an archive is opened without downloading it', (tester) async {
      final task = hubTask('С архивом');
      repository
        ..add(task)
        ..details[task.id] = HubDetail(
          task: task,
          files: const [HubFile(id: 'z', name: 'Папка.zip')],
          actions: const {},
        )
        ..archiveResult = const HubArchive(
          entries: [
            (
              index: 0,
              name: 'Иск.pdf',
              folder: 'Суд',
              size: 2048,
              locked: false,
            ),
            (index: 1, name: 'Тайна.pdf', folder: '', size: 1, locked: true),
          ],
        );
      await open(tester);
      await tap(tester, find.text('Задача С архивом'));
      await tap(tester, find.text('Файлы'));
      await tap(tester, find.text('Папка.zip'));
      expect(find.text('Суд · 2 КБ'), findsOneWidget);
      await tap(tester, find.text('Тайна.pdf'));
      expect(repository.calls, ['archive С архивом z']);
      await tap(tester, find.text('Иск.pdf'));
      expect(repository.calls.last, 'entry 0');
      expect(find.byType(FilePreviewPage), findsOneWidget);
    }, variant: variant);

    testWidgets('own tasks are grouped, filtered and found', (tester) async {
      repository
        ..add(hubTask('Первая', due: hubDay(-2)))
        ..add(hubTask('Готовая', column: 'done'))
        ..add(hubTask('Чужая', assignees: const [boris]));
      await open(tester);
      expect(find.text('Задача Первая'), findsOneWidget);
      expect(find.textContaining('просрочено 2 д'), findsOneWidget);
      expect(find.text('Задача Готовая'), findsNothing);
      expect(find.text('Задача Чужая'), findsNothing);
      await tap(tester, find.byKey(const ValueKey('hub-group-done')));
      expect(find.text('Задача Готовая'), findsOneWidget);
      await tap(tester, find.text('Просроченные'));
      expect(find.text('Задача Готовая'), findsNothing);
      await tester.enterText(find.byType(TextField), 'ничего');
      await tester.pumpAndSettle();
      expect(find.text('Задач нет'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a task goes from start to review', (tester) async {
      repository.add(
        hubTask('А', reviewers: const []),
        actions: {HubAction.take},
      );
      await open(tester);
      await tap(tester, find.text('Задача А'));
      await tap(tester, find.text('Взять в работу'));
      expect(find.text('На проверку'), findsOneWidget);
      expect(repository.calls, ['take "" null']);
      await tap(tester, find.text('На проверку'));
      expect(repository.calls.last, 'submit "" null');
      expect(find.text('Закрыть'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a task without reviewers asks for one', (tester) async {
      repository.add(
        hubTask('А', column: 'progress', reviewers: const []),
        actions: {HubAction.submit},
      );
      await open(tester);
      await tap(tester, find.text('Задача А'));
      await tap(tester, find.text('На проверку'));
      await tap(tester, find.byKey(const ValueKey('hub-person-8')));
      expect(repository.calls, ['submit "" 8']);
    }, variant: variant);

    testWidgets('a reviewer returns work with a reason', (tester) async {
      repository.add(
        hubTask(
          'А',
          column: 'associate',
          assignees: const [boris],
          reviewers: const [HubReviewer(7)],
        ),
        actions: {HubAction.approve, HubAction.returned},
      );
      await open(tester);
      expect(find.text('1'), findsWidgets);
      await tap(tester, find.text('Проверка'));
      await tap(tester, find.text('Задача А'));
      expect(find.text('Утвердить'), findsOneWidget);
      await tap(tester, find.text('Вернуть'));
      await tester.enterText(find.byType(TextField).last, 'Исправить');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Вернуть').last);
      expect(repository.calls, ['returned "Исправить" null']);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('the menu moves, reminds and archives', (tester) async {
      repository.add(hubTask('А', column: 'associate'));
      await open(tester);
      await tap(tester, find.text('Задача А'));
      final more = find.byTooltip('Действия с задачей');
      await tap(tester, more);
      await tap(tester, find.text('Напомнить проверяющему'));
      expect(find.text('Напоминание отправлено'), findsOneWidget);
      await tap(tester, more);
      await tap(tester, find.text('Переместить в колонку'));
      await tap(tester, find.text('На паузе'));
      expect(repository.lastPatch, const HubMovePatch('hold'));
      await tap(tester, more);
      await tap(tester, find.text('В архив'));
      await tap(tester, find.text('В архив').last);
      expect(repository.lastPatch, const HubFlagsPatch(archived: true));
      expect(find.text('В архиве'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('people, checklist, files and chat', (tester) async {
      repository.add(hubTask('А'));
      await open(tester);
      await tap(tester, find.text('Задача А'));
      await tap(tester, find.text('Ответственные'));
      await tap(tester, find.byKey(const ValueKey('hub-person-9')));
      await tap(tester, find.text('Готово'));
      expect(repository.lastPatch, const HubAssigneesPatch([me, vera]));

      final check = find.byKey(const ValueKey('hub-check-text'));
      await tester.ensureVisible(check);
      await tester.enterText(
        find.descendant(of: check, matching: find.byType(TextField)),
        'Проверить устав',
      );
      await tap(tester, find.byTooltip('Добавить пункт'));
      await tap(tester, find.text('Проверить устав'));
      expect(find.text('Чек-лист (1 из 1)'), findsOneWidget);

      await tap(tester, find.text('Файлы'));
      await tap(tester, find.text('Добавить файлы'));
      await tap(tester, find.text('Файл'));
      expect(device.picks.single, (FileSource.file, true, false));
      await tap(tester, find.text('scan.jpg'));
      expect(find.byType(FilePreviewPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Скачать'));
      expect(device.saved, ['scan.jpg']);
      await tap(tester, find.byTooltip('Удалить файл'));
      await tap(tester, find.text('Удалить'));
      expect(find.text('Файлов пока нет'), findsOneWidget);

      await tap(tester, find.text('Чат'));
      final message = find.byKey(const ValueKey('hub-comment-text'));
      await tester.enterText(
        find.descendant(of: message, matching: find.byType(TextField)),
        'Добрый день',
      );
      await tap(tester, find.byTooltip('Отправить сообщение'));
      expect(find.text('Добрый день'), findsOneWidget);
      await tap(tester, find.text('История'));
      expect(find.text('Событий пока нет'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a new task needs a project', (tester) async {
      await open(tester);
      await tap(tester, find.byTooltip('Новая задача'));
      expect(find.text(hubDate(hubDay(4))), findsOneWidget);
      final title = find.byKey(const ValueKey('hub-title'));
      await tester.enterText(
        find.descendant(of: title, matching: find.byType(TextField)),
        'Устав',
      );
      await tap(tester, find.text('Создать'));
      expect(find.text('Выберите проект'), findsNWidgets(2));
      await tap(tester, find.text('Выберите проект').first);
      await tap(tester, find.byKey(const ValueKey('hub-matter-p2')));
      await tap(tester, find.text('Создать'));
      expect(repository.draft?.matter?.id, 'p2');
      expect(repository.draft?.assignees, [me]);
      expect(repository.draft?.internalOn, hubDay(2));
      expect(find.text('Устав'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a project and a colleague list their tasks', (tester) async {
      repository
        ..add(hubTask('Общая', assignees: const [boris]))
        ..add(hubTask('Другая', projectId: 'p2'));
      await open(tester);
      await tap(tester, find.text('Проекты'));
      expect(find.text('1 из 4'), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('hub-project-p1')));
      expect(find.text('Задача Общая'), findsOneWidget);
      expect(find.text('Задача Другая'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(tester, find.text('Команда'));
      await tester.scrollUntilVisible(
        find.text('Открыто: 4'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, find.byKey(const ValueKey('hub-member-t1-8')));
      expect(find.text('Задача Общая'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a lead gives temporary access', (tester) async {
      await open(tester);
      await tap(tester, find.text('Команда'));
      await tester.scrollUntilVisible(
        find.text('Дать временный доступ'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, find.text('Дать временный доступ'));
      expect(find.byKey(const ValueKey('hub-person-8')), findsNothing);
      await tap(tester, find.byKey(const ValueKey('hub-person-30')));
      await tap(
        tester,
        find.text(platform == TargetPlatform.iOS ? 'Готово' : 'OK'),
      );
      expect(repository.calls, ['grant t1 30 ${hubYmd(hubDay(7))}']);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('a lead closes temporary access', (tester) async {
      repository.teamRows = [
        HubTeam(
          id: 't1',
          name: 'Команда А',
          members: const [me],
          canManage: true,
          grants: [HubGrant(id: 'g', person: guest, expiresOn: hubDay(3))],
        ),
      ];
      await open(tester);
      await tap(tester, find.text('Команда'));
      expect(find.text('Доступ до ${hubDate(hubDay(3))}'), findsOneWidget);
      await tap(tester, find.byTooltip('Закрыть доступ'));
      await tap(tester, find.text('Закрыть доступ').last);
      expect(repository.calls, ['revoke t1 g']);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('the day shows time and opens a task', (tester) async {
      repository
        ..add(hubTask('А'))
        ..dayResult = (
          people: const [
            HubDayPerson(
              id: 8,
              name: 'Борис Лесной',
              entries: [HubTimeEntry(id: 't', hours: 1.5, project: 'Альфа')],
              events: [
                HubEvent(id: 'e', kind: 'taken', task: 'Устав', taskId: 'А'),
              ],
            ),
            HubDayPerson(id: 9),
          ],
          timeDenied: false,
        );
      await open(tester);
      await tap(tester, find.text('День'));
      expect(find.text('Вера Озёрная'), findsOneWidget);
      await tap(tester, find.text('1.5 ч · Действий: 1'));
      expect(find.text('Альфа'), findsOneWidget);
      await tap(tester, find.byTooltip('Предыдущий день'));
      expect(repository.calls.last, 'day ${hubYmd(hubDay(-1))}');
      await tap(tester, find.text('Принята в работу'));
      expect(find.text('Инструкции'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: variant);

    testWidgets('narrow screens and large text fit', (tester) async {
      repository.add(
        hubTask(
          'с очень длинным названием, которое не помещается в строку',
          due: hubDay(1),
          priority: HubPriority.high,
          assignees: const [me, boris, vera],
        ),
        actions: {HubAction.approve, HubAction.returned},
      );
      await open(tester, size: const Size(320, 640), scale: 1.4);
      for (final tab in ['Проверка', 'Проекты', 'Команда', 'День', 'Задачи']) {
        await tap(tester, find.text(tab).last);
        expect(tester.takeException(), isNull, reason: tab);
      }
      await tap(tester, find.textContaining('с очень длинным'));
      for (final tab in ['Файлы', 'Чат', 'История', 'Детали']) {
        await tap(tester, find.text(tab));
        expect(tester.takeException(), isNull, reason: tab);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Новая задача'));
      expect(tester.takeException(), isNull);
      await open(tester, size: const Size(1100, 700));
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(tester.takeException(), isNull);
    }, variant: variant);
  }

  testWidgets('a trainee does not see the day', (tester) async {
    await open(tester, user: hubUser('Trainee'));
    expect(find.text('День'), findsNothing);
    expect(find.text('Команда'), findsOneWidget);
  });

  testWidgets('a failed load can be repeated', (tester) async {
    repository.problem = hubOffline;
    await open(tester);
    expect(find.text('Нет связи'), findsOneWidget);
    repository
      ..problem = null
      ..add(hubTask('А'));
    await tap(tester, find.text('Повторить'));
    expect(find.text('Задача А'), findsOneWidget);
  });
}
