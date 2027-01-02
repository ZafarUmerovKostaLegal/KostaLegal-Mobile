import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/todo/domain/todo_models.dart';

import 'todo_test_support.dart';

Future<void> _close(WidgetTester tester) async {
  Navigator.of(tester.element(find.byType(BottomSheet).last)).pop();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows columns, cards and archive counter in both themes', (
    tester,
  ) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpTodo(tester, FakeTodoRepository(), brightness: brightness);
      expect(find.text('Проекты по клиентам'), findsOneWidget);
      expect(find.text('Подготовить договор аренды'), findsOneWidget);
      expect(find.text('Архивная задача'), findsNothing);
      expect(find.text('1/2'), findsOneWidget);
      expect(find.text('12.03'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('fits landscape and narrow screens', (tester) async {
    for (final size in const [Size(844, 390), Size(320, 568)]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpTodo(tester, FakeTodoRepository(), size: size);
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.tap(find.byTooltip('Планировщик'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$size planner');
      await _close(tester);
    }
  });

  testWidgets('search filters cards and can be cleared', (tester) async {
    await pumpTodo(tester, FakeTodoRepository());
    await tester.enterText(find.byType(TextField), 'банк');
    await tester.pumpAndSettle();
    expect(find.text('Позвонить в банк'), findsOneWidget);
    expect(find.text('Подготовить договор аренды'), findsNothing);
    await tester.tap(find.byTooltip('Очистить'));
    await tester.pumpAndSettle();
    expect(find.text('Проекты по клиентам'), findsOneWidget);
    expect(find.text('Подготовить договор аренды'), findsOneWidget);
  });

  testWidgets('system back clears the search first', (tester) async {
    await pumpTodo(tester, FakeTodoRepository());
    await tester.enterText(find.byType(TextField), 'банк');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('банк'), findsNothing);
    expect(find.text('Подготовить договор аренды'), findsOneWidget);
  });

  testWidgets('the header takes a single compact row', (tester) async {
    await pumpTodo(tester, FakeTodoRepository());
    final board = tester.getTopLeft(find.byKey(const ValueKey('todo-board')));
    expect(board.dy, lessThanOrEqualTo(56));
  });

  testWidgets('typing a search in landscape does not overflow', (tester) async {
    await pumpTodo(tester, FakeTodoRepository(), size: const Size(844, 390));
    tester.view.viewInsets = const FakeViewPadding(bottom: 420);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'банк');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('search and options sit below the board', (tester) async {
    for (final keyboard in [0.0, 300.0]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpTodo(tester, FakeTodoRepository());
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
      await tester.pumpAndSettle();
      final board = tester.getRect(find.byKey(const ValueKey('todo-board')));
      for (final item in [
        find.byType(TextField),
        find.byTooltip('Планировщик'),
        find.byTooltip('Дополнительно'),
      ]) {
        final rect = tester.getRect(item);
        expect(rect.top, greaterThanOrEqualTo(board.bottom));
        expect(rect.bottom, lessThanOrEqualTo(844 - keyboard));
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the board and its columns reopen where they were left', (
    tester,
  ) async {
    final memory = FakeTodoViewMemory();
    TodoBoard board() => TodoBoard(
      id: 1,
      title: 'Большая',
      role: 'owner',
      columns: [
        for (var c = 11; c <= 16; c++)
          TodoColumn(
            id: c,
            title: 'Колонка $c',
            cards: [
              for (var i = 0; i < 40; i++)
                TodoCard(id: '$c$i', title: 'Карточка $c-$i'),
            ],
          ),
      ],
    );
    await pumpTodo(tester, FakeTodoRepository(board: board()), memory: memory);
    await tester.drag(find.text('Карточка 11-2'), const Offset(0, -400));
    await tester.pumpAndSettle();
    final list = memory.scrolls[1]!.columns[11]!;
    expect(list, greaterThan(0));
    await tester.drag(
      find.byKey(const ValueKey('todo-board')),
      const Offset(-700, 0),
    );
    await tester.pumpAndSettle();
    final offset = memory.scrolls[1]!.board;
    expect(offset, greaterThan(0));
    expect(memory.scrolls[1]!.columns[11], list);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpTodo(tester, FakeTodoRepository(board: board()), memory: memory);
    ScrollPosition position(Finder of) => tester
        .state<ScrollableState>(
          find.descendant(of: of, matching: find.byType(Scrollable)).first,
        )
        .position;
    final view = find.byKey(const ValueKey('todo-board'));
    expect(position(view).pixels, offset);
    position(view).jumpTo(0);
    await tester.pumpAndSettle();
    expect(position(find.byKey(const ValueKey(11))).pixels, list);
  });

  testWidgets('the back button sits in the board row and leaves the page', (
    tester,
  ) async {
    var backs = 0;
    await pumpTodo(tester, FakeTodoRepository(), onBack: () => backs++);
    final back = find.byTooltip('Назад');
    expect(
      tester.getCenter(back).dy,
      tester.getCenter(find.text('Проекты по клиентам')).dy,
    );
    await tester.tap(back);
    expect(backs, 1);
  });

  testWidgets('the progress line runs along the top edge while saving', (
    tester,
  ) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository);
    final line = find.byType(LinearProgressIndicator);
    Finder top() => find.ancestor(of: line, matching: find.byType(Positioned));
    expect(top(), findsNothing);
    final board = find.byKey(const ValueKey('todo-board'));
    final before = tester.getTopLeft(board);
    final gate = repository.gate = Completer<void>();
    await tester.tap(find.byTooltip('Отметить выполнено').first);
    await tester.pump();
    expect(tester.getTopLeft(top()), Offset.zero);
    expect(tester.getSize(top()).width, 390);
    expect(tester.getTopLeft(board), before);
    repository.gate = null;
    gate.complete();
    await tester.pumpAndSettle();
    expect(top(), findsNothing);
  });

  testWidgets('a photo is shaded only under the status bar', (tester) async {
    for (final background in [null, '/api/v1/media/a.png']) {
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpTodo(
        tester,
        FakeTodoRepository(board: sampleBoard(background: background)),
        wrap: (page) => MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            padding: EdgeInsets.only(top: 40),
          ),
          child: page,
        ),
      );
      final shade = find.byKey(const ValueKey('todo-status-shade'));
      expect(shade, background == null ? findsNothing : findsOneWidget);
      if (background != null) expect(tester.getSize(shade).height, 72);
    }
  });

  testWidgets('the header stays below the status bar', (tester) async {
    await pumpTodo(
      tester,
      FakeTodoRepository(),
      onBack: () {},
      wrap: (page) => MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 844),
          padding: EdgeInsets.only(top: 40),
          viewPadding: EdgeInsets.only(top: 40),
        ),
        child: page,
      ),
    );
    expect(
      tester.getTopLeft(find.byTooltip('Назад')).dy,
      greaterThanOrEqualTo(40),
    );
  });

  testWidgets('invites open from the menu', (tester) async {
    await pumpTodo(tester, FakeTodoRepository());
    await tester.tap(find.byTooltip('Дополнительно'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Приглашения'));
    await tester.pumpAndSettle();
    expect(find.text('Нет ожидающих приглашений'), findsOneWidget);
  });

  testWidgets('a card is dragged by its handle to another column', (
    tester,
  ) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository, size: const Size(900, 700));
    final handle = find.descendant(
      of: find.ancestor(
        of: find.text('Подготовить договор аренды'),
        matching: find.byType(InkWell),
      ),
      matching: find.byIcon(Icons.drag_indicator_rounded),
    );
    final gesture = await tester.startGesture(tester.getCenter(handle.first));
    await tester.pump();
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    final target = tester.getRect(find.text('Отчёт партнёру'));
    await gesture.moveTo(target.center + const Offset(0, 60));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byKey(const ValueKey('todo-drop-line')), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
      [for (final c in repository.only.columns[1].cards) c.id],
      ['110', '100'],
    );
    expect(find.byKey(const ValueKey('todo-drop-line')), findsNothing);
  });

  testWidgets('cards are completed, moved and archived from the menu', (
    tester,
  ) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository);
    await tester.tap(find.byTooltip('Отметить выполнено').first);
    await tester.pumpAndSettle();
    expect(repository.only.columns[0].cards[0].completed, isTrue);

    await tester.longPress(find.text('Позвонить в банк'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Переместить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Позже').last);
    await tester.pumpAndSettle();
    expect(repository.only.columns[2].cards.single.id, '101');

    await tester.longPress(find.text('Подготовить договор аренды'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Архивировать'));
    await tester.pumpAndSettle();
    expect(find.text('Подготовить договор аренды'), findsNothing);
  });

  testWidgets('a new card opens right after it is added', (tester) async {
    await pumpTodo(tester, FakeTodoRepository());
    await tester.tap(find.text('Добавить карточку').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Новая задача');
    await tester.pump();
    await tester.tap(find.text('Добавить'));
    await tester.pumpAndSettle();
    expect(find.text('Активность'), findsOneWidget);
    expect(find.text('Новая задача'), findsNWidgets(2));
  });

  testWidgets('the card saves its description, checklist and comment', (
    tester,
  ) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository);
    await tester.tap(find.text('Подготовить договор аренды'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Подписи'));
    await tester.tap(find.text('Подписи'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);

    final description = find.widgetWithText(TextField, 'Проверить реквизиты');
    await tester.ensureVisible(description);
    await tester.enterText(description, 'Новый текст');

    final comment = find.widgetWithText(TextField, 'Написать комментарий…');
    await tester.ensureVisible(comment);
    await tester.enterText(comment, 'Готово');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Отправить'));
    await tester.tap(find.byTooltip('Отправить'));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('comment Готово'));
    expect(find.text('Жду правки от клиента'), findsOneWidget);

    await _close(tester);
    expect(repository.only.columns[0].cards[0].description, 'Новый текст');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a description is kept when the sheet closes while typing', (
    tester,
  ) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository);
    await tester.tap(find.text('Подготовить договор аренды'));
    await tester.pumpAndSettle();
    final description = find.widgetWithText(TextField, 'Проверить реквизиты');
    await tester.ensureVisible(description);
    await tester.enterText(description, 'Не потерять');
    await _close(tester);
    expect(repository.only.columns[0].cards[0].description, 'Не потерять');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a description is sent again after a failed save', (
    tester,
  ) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository);
    await tester.tap(find.text('Подготовить договор аренды'));
    await tester.pumpAndSettle();
    final description = find.widgetWithText(TextField, 'Проверить реквизиты');
    await tester.ensureVisible(description);
    await tester.enterText(description, 'Важный текст');
    repository.failure = NetworkException('нет сети');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(
      repository.only.columns[0].cards[0].description,
      'Проверить реквизиты',
    );
    repository.failure = null;
    await _close(tester);
    expect(repository.only.columns[0].cards[0].description, 'Важный текст');
  });

  testWidgets('card panels open without errors', (tester) async {
    await pumpTodo(tester, FakeTodoRepository());
    await tester.tap(find.text('Подготовить договор аренды'));
    await tester.pumpAndSettle();
    for (final (button, marker) in const [
      ('Метки', 'Метки доски'),
      ('Даты', 'Сбросить срок'),
      ('Участники', 'Вера Цой'),
    ]) {
      await tester.tap(find.widgetWithText(ActionChip, button));
      await tester.pumpAndSettle();
      expect(find.text(marker), findsOneWidget, reason: button);
      await _close(tester);
    }
    await tester.tap(find.widgetWithText(ActionChip, 'Даты'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сбросить срок'));
    await tester.pumpAndSettle();
    expect(find.text('Сначала выберите срок'), findsOneWidget);
  });

  testWidgets('columns are renamed and deleted only after confirmation', (
    tester,
  ) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository);
    Future<void> menu(String item) async {
      await tester.tap(find.byTooltip('Ещё').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
    }

    await menu('Переименовать');
    await tester.enterText(find.byType(TextField).last, 'Сейчас');
    await tester.pump();
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(find.text('Сейчас'), findsOneWidget);

    await menu('Удалить колонку');
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(repository.calls, isNot(contains('deleteColumn 10')));
    await menu('Удалить колонку');
    await tester.tap(find.text('Удалить'));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('deleteColumn 10'));
  });

  testWidgets('a collapsed column opens again', (tester) async {
    await pumpTodo(tester, FakeTodoRepository());
    await tester.tap(find.byTooltip('Свернуть колонку').first);
    await tester.pumpAndSettle();
    expect(find.text('Подготовить договор аренды'), findsNothing);
    await tester.tap(find.text('Сегодня'));
    await tester.pumpAndSettle();
    expect(find.text('Подготовить договор аренды'), findsOneWidget);
  });

  testWidgets('viewers cannot change anything', (tester) async {
    await pumpTodo(
      tester,
      FakeTodoRepository(board: sampleBoard(role: 'viewer')),
    );
    expect(
      find.text('Режим просмотра: доску нельзя редактировать.'),
      findsOneWidget,
    );
    expect(find.text('Добавить карточку'), findsNothing);
    expect(find.byTooltip('Отметить выполнено'), findsNothing);
    expect(find.byIcon(Icons.drag_indicator_rounded), findsNothing);
    await tester.tap(find.byTooltip('Дополнительно'));
    await tester.pumpAndSettle();
    expect(find.text('Экспорт данных'), findsOneWidget);
    expect(find.text('Участники доски'), findsNothing);
    expect(find.text('Удалить доску'), findsNothing);
  });

  testWidgets('participants edit cards but not the structure', (tester) async {
    await pumpTodo(
      tester,
      FakeTodoRepository(board: sampleBoard(role: 'participant')),
    );
    expect(find.textContaining('только на отдельных задачах'), findsOneWidget);
    expect(find.text('Добавить карточку'), findsNothing);
    expect(find.byTooltip('Отметить выполнено'), findsWidgets);
  });

  testWidgets('a shared board is created with employees', (tester) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository);
    await tester.tap(find.byTooltip('Выбрать другую доску'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Новая доска'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Общая доска');
    await tester.pump();
    await tester.tap(find.text('Общая'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Борис Ли'));
    await tester.tap(find.text('Борис Ли'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать доску'));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('create Общая доска #0ea5e9 [2]'));
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Общая доска'), findsOneWidget);
  });

  testWidgets('members get a new role and can be removed', (tester) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository);
    await tester.tap(find.byTooltip('Дополнительно'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Участники доски'));
    await tester.pumpAndSettle();
    expect(find.text('Владелец'), findsOneWidget);
    await tester.tap(find.text('Борис Ли'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Редактор').last);
    await tester.pumpAndSettle();
    expect(repository.calls, contains('role 2 editor'));
    await tester.tap(find.text('Борис Ли'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Исключить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Исключить'));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('removeMember 2'));
  });

  testWidgets('the archive restores and clears cards', (tester) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository);
    await tester.tap(find.byTooltip('Дополнительно'));
    await tester.pumpAndSettle();
    expect(find.text('В архиве: 2'), findsOneWidget);
    await tester.tap(find.text('Архив'));
    await tester.pumpAndSettle();
    expect(find.text('Архивная задача'), findsOneWidget);
    await tester.tap(find.text('Списки 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Восстановить'));
    await tester.pumpAndSettle();
    expect(repository.only.columns.last.archived, isFalse);
    await tester.tap(find.text('Карточки 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Очистить архив (1)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 карточка'), findsOneWidget);
    await tester.tap(find.text('Очистить'));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('deleteCard 102'));
    expect(find.text('Архив пуст'), findsOneWidget);
  });

  testWidgets('the planner shows events and creates one at the chosen hour', (
    tester,
  ) async {
    final repository = FakeTodoRepository()
      ..events = [
        todoEvent('a', DateTime(2026, 3, 11, 12), subject: 'Созвон'),
        todoEvent('b', DateTime(2026, 3, 13, 12), subject: 'Суд'),
      ];
    await pumpTodo(tester, repository);
    await tester.tap(find.byTooltip('Планировщик'));
    await tester.pumpAndSettle();
    expect(find.text('Март 2026'), findsOneWidget);
    expect(find.text('12:00 – 13:00'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('planner-2026-3-13')));
    await tester.pumpAndSettle();
    expect(find.text('Пт, 13 мар'), findsOneWidget);
    await tester.tap(find.text('11:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить событие'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(TextField),
          )
          .first,
      'Звонок',
    );
    await tester.pump();
    await tester.tap(find.text('Создать событие'));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('event Звонок 11-12'));
    await _close(tester);
  });

  testWidgets('without Outlook the planner offers to connect it', (
    tester,
  ) async {
    await pumpTodo(tester, FakeTodoRepository()..connected = false);
    await tester.tap(find.byTooltip('Планировщик'));
    await tester.pumpAndSettle();
    expect(find.text('Подключить'), findsOneWidget);
    expect(find.text('Добавить событие'), findsNothing);
    await _close(tester);
  });

  testWidgets('invites are announced and can be declined', (tester) async {
    final repository = FakeTodoRepository()
      ..pendingInvites = const [
        TodoInvite(
          id: 1,
          boardId: 5,
          boardTitle: 'Чужая доска',
          role: 'viewer',
          status: 'pending',
        ),
      ];
    await pumpTodo(tester, repository, openInvites: true);
    expect(find.text('Чужая доска'), findsOneWidget);
    expect(find.text('Роль: Просмотр'), findsOneWidget);
    await tester.tap(find.text('Отклонить'));
    await tester.pumpAndSettle();
    expect(repository.calls, contains('decline 1'));
    expect(find.text('Нет ожидающих приглашений'), findsOneWidget);
  });

  testWidgets('a failed change is explained on the board', (tester) async {
    final repository = FakeTodoRepository();
    await pumpTodo(tester, repository);
    repository.failure = NetworkException('нет сети');
    await tester.tap(find.byTooltip('Отметить выполнено').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('нет сети'), findsOneWidget);
    await tester.tap(find.text('Понятно'));
    await tester.pumpAndSettle();
    expect(find.textContaining('нет сети'), findsNothing);
  });

  testWidgets('export saves the file', (tester) async {
    final files = FakeTodoFiles();
    await pumpTodo(tester, FakeTodoRepository(), files: files);
    await tester.tap(find.byTooltip('Дополнительно'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Экспорт данных'));
    await tester.pumpAndSettle();
    expect(files.saved, ['board.json']);
  });
}
