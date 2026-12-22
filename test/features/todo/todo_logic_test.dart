import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/todo/domain/todo_logic.dart';
import 'package:kosta_legal/features/todo/domain/todo_models.dart';

import 'todo_test_support.dart';

TodoCard _card(String id, {String? title, bool done = false, DateTime? at}) =>
    TodoCard(id: id, title: title ?? id, completed: done, createdAt: at);

List<String> _ids(List<TodoCard> cards) => [for (final c in cards) c.id];

void main() {
  test('roles decide who edits structure and cards', () {
    for (final (role, structure, cards, delete) in const [
      ('owner', true, true, true),
      ('Editor', true, true, false),
      ('viewer', false, false, false),
      ('participant', false, true, false),
    ]) {
      final access = TodoAccess(role);
      expect(
        [access.canEditStructure, access.canEditCards, access.canDeleteBoard],
        [structure, cards, delete],
        reason: role,
      );
    }
    expect(canRenameTodoBoard(null), isTrue);
    expect(canRenameTodoBoard('viewer'), isFalse);
  });

  test('the last opened board wins, then the current one, then the first', () {
    const items = [TodoBoardSummary(id: 1), TodoBoardSummary(id: 2)];
    int? pick({int? last, int? current}) => preferredTodoBoard(
      TodoBoardsList(items: items, lastSelectedId: last, currentId: current),
    );
    expect(pick(last: 2, current: 1), 2);
    expect(pick(last: 9, current: 2), 2);
    expect(pick(last: 9, current: 8), 1);
    expect(preferredTodoBoard(const TodoBoardsList()), isNull);
    expect(
      todoBoardAfterDelete(
        const TodoBoardsList(items: items, lastSelectedId: 1),
        1,
      ),
      2,
    );
  });

  test('sorting keeps equal cards in place', () {
    final cards = [
      _card('1', title: 'Ёлка', at: DateTime(2026, 1, 2)),
      _card('2', title: 'Арбуз', done: true, at: DateTime(2026)),
      _card('3', title: 'Жук', at: DateTime(2026, 1, 3)),
    ];
    expect(_ids(sortTodoCards(cards, TodoSort.board)), ['1', '2', '3']);
    expect(_ids(sortTodoCards(cards, TodoSort.az)), ['2', '1', '3']);
    expect(_ids(sortTodoCards(cards, TodoSort.za)), ['3', '1', '2']);
    expect(_ids(sortTodoCards(cards, TodoSort.newest)), ['3', '1', '2']);
    expect(_ids(sortTodoCards(cards, TodoSort.oldest)), ['2', '1', '3']);
    expect(_ids(sortTodoCards(cards, TodoSort.doneLast)), ['1', '3', '2']);
  });

  test('columns combine calendar cards, search and hidden done cards', () {
    final board = sampleBoard();
    const event = TodoCard(id: 'cal-a', title: 'Созвон', calendarEventId: 'a');
    List<TodoColumnView> build({
      String search = '',
      Set<int> hide = const {},
      Map<String, int> moved = const {},
    }) => buildTodoColumns(
      board: board,
      calendarCards: const {
        10: [event],
      },
      calendarColumns: moved,
      hideCompleted: hide,
      search: search,
    );

    expect(build().length, 3);
    expect(_ids(build().first.cards), ['cal-a', '100', '101']);
    expect(build().first.done, 1);
    expect(_ids(build(hide: {10}).first.cards), ['cal-a', '100']);
    expect(_ids(build(search: ' ДОГОВОР ').first.cards), ['100']);
    expect(_ids(build(search: 'срочно').first.cards), ['100']);
    expect(_ids(build(moved: {'a': 12}).last.cards), ['cal-a']);
    expect(_ids(build(moved: {'a': 999}).first.cards).first, 'cal-a');
  });

  test('a drop produces the new order only when something changed', () {
    const event = TodoCard(id: 'cal-a', title: 'a', calendarEventId: 'a');
    final manual = [_card('1'), _card('2'), _card('3')];
    final displayed = [event, ...manual];
    List<int>? drop(String id, int at) => todoOrderAfterDrop(
      displayed: displayed,
      manual: manual,
      cardId: id,
      insertIndex: at,
    );
    expect(drop('3', 1), [3, 1, 2]);
    expect(drop('3', 0), [3, 1, 2]);
    expect(drop('1', 3), [2, 3, 1]);
    expect(drop('1', 1), isNull);
    expect(drop('cal-a', 2), isNull);
    expect(todoManualPosition(displayed, manual, 2), 1);
    expect(todoManualPosition(displayed, manual, 99), 3);
  });

  test('board changes move cards and swap columns', () {
    final moved = moveTodoCard(
      sampleBoard(),
      cardId: '100',
      toColumnId: 11,
      position: 1,
    );
    expect(_ids(moved.columns[0].cards), ['101', '102']);
    expect(_ids(moved.columns[1].cards), ['110', '100']);
    final swapped = swapTodoColumns(sampleBoard(), 10, 12);
    expect([for (final c in swapped.columns) c.id], [12, 11, 10, 13]);
    expect(newestTodoCard(sampleBoard(), 10)!.id, '102');
    expect(newestTodoCard(sampleBoard(), 12), isNull);
  });

  test('calendar events land in today, this week and later', () {
    final columns = sampleBoard().activeColumns;
    final split = splitTodoCalendar(
      [
        todoEvent('today', DateTime(2026, 3, 11, 14)),
        todoEvent('week', DateTime(2026, 3, 15, 9)),
        todoEvent('later', DateTime(2026, 3, 16, 9)),
        todoEvent('past', DateTime(2026, 3, 11, 8)),
      ],
      columns,
      todoNow,
    );
    expect(split.byColumn[10]!.single.id, 'cal-today');
    expect(split.byColumn[11]!.single.id, 'cal-week');
    expect(split.byColumn[12]!.single.id, 'cal-later');
    expect(split.expired.single.calendarEventId, 'past');
    expect(split.expired.single.completed, isTrue);

    final renamed = splitTodoCalendar(
      [todoEvent('today', DateTime(2026, 3, 11, 14))],
      const [
        TodoColumn(id: 1, title: 'Входящие'),
        TodoColumn(id: 2, title: ' СЕГОДНЯ '),
      ],
      todoNow,
    );
    expect(renamed.byColumn.keys, [2]);
  });

  test('planner helpers cover hours, grid and loading range', () {
    final night = todoEvent('n', DateTime(2026, 3, 11, 23), hours: 2);
    expect(todoEventOnDay(night, DateTime(2026, 3, 12)), isTrue);
    expect(todoEventInHour(night, DateTime(2026, 3, 12), 0), isTrue);
    expect(todoEventInHour(night, DateTime(2026, 3, 12), 1), isFalse);
    expect(todoEventTime(night), '23:00 – 01:00');
    final grid = todoMonthGrid(DateTime(2026, 3));
    expect(grid.length, 42);
    expect(grid.first, DateTime(2026, 2, 23));
    final range = todoCalendarRange(DateTime(2026, 6), todoNow);
    expect(range.from, DateTime(2026, 2));
    expect(range.to, DateTime(2026, 8));
  });

  test('people lists skip system, blocked and already added users', () {
    expect(
      isHiddenTodoPerson(const TodoPerson(id: 1, email: 'admin@x.uz')),
      isTrue,
    );
    expect(
      isHiddenTodoPerson(
        const TodoPerson(id: 1, name: 'Главный  администратор'),
      ),
      isTrue,
    );
    const people = [
      TodoPerson(id: 3, name: 'Пётр'),
      TodoPerson(id: 1, name: 'Анна'),
      TodoPerson(id: 2, name: 'Бывший', unavailable: true),
    ];
    expect([for (final p in filterTodoPeople(people, '')) p.id], [1, 3]);
    expect([for (final p in filterTodoPeople(people, 'петр')) p.id], [3]);
    expect(filterTodoPeople(people, 'анна', exclude: {1}), isEmpty);
    expect(todoInitials('Анна Ким'), 'АК');
    expect(todoInitial('№ 5'), '№');
  });

  test('archive lists archived cards and past events', () {
    final items = archivedTodoCards(sampleBoard(), const [
      TodoCard(id: 'cal-p', title: 'Прошло', calendarEventId: 'p'),
    ]);
    expect([for (final i in items) i.card.id], ['102', 'cal-p']);
    expect(items.first.columnTitle, 'Сегодня');
  });
}
