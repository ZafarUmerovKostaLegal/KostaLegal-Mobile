import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/todo/domain/todo_logic.dart';
import 'package:kosta_legal/features/todo/domain/todo_models.dart';
import 'package:kosta_legal/features/todo/presentation/bloc/todo_cubit.dart';

import 'todo_test_support.dart';

Future<TodoCubit> _ready(FakeTodoRepository repository) async {
  final cubit = TodoCubit(repository: repository, clock: () => todoNow);
  addTearDown(cubit.close);
  await cubit.load();
  await pumpEventQueue();
  return cubit;
}

extension on TodoCubit {
  TodoCard card(String id) => state.card(id, now())!;
  List<String> ids(int column) => [
    for (final v in state.columns(now()))
      if (v.column.id == column)
        for (final c in v.cards) c.id,
  ];
}

void main() {
  test('loads the board, people and calendar', () async {
    final cubit = await _ready(FakeTodoRepository());
    expect(cubit.state.load, TodoLoad.ready);
    expect(cubit.state.board!.id, 1);
    expect(cubit.state.person(1).label, 'Анна Ким');
    expect(cubit.state.calendarConnected, isTrue);
  });

  test('a user without boards gets the default one', () async {
    final repository = FakeTodoRepository()..store.clear();
    final cubit = await _ready(repository);
    expect(cubit.state.board!.id, 50);
    expect(cubit.state.boards.items.single.id, 50);
  });

  test('a failed load can be retried', () async {
    final repository = FakeTodoRepository()..failure = Exception('сбой');
    final cubit = await _ready(repository);
    expect(cubit.state.load, TodoLoad.error);
    repository.failure = null;
    await cubit.load();
    expect(cubit.state.load, TodoLoad.ready);
  });

  test('changes appear at once and survive the previous response', () async {
    final repository = FakeTodoRepository();
    final cubit = await _ready(repository);
    final gate = repository.gate = Completer<void>();
    final first = cubit.setCompleted(cubit.card('100'), completed: true);
    final second = cubit.renameCard(cubit.card('110'), 'Новое имя');
    expect(cubit.card('100').completed, isTrue);
    expect(cubit.card('110').title, 'Новое имя');
    expect(cubit.state.saving, isTrue);

    repository.gate = null;
    gate.complete();
    await first;
    expect(cubit.card('110').title, 'Новое имя');
    await second;
    expect(cubit.state.saving, isFalse);
    expect(
      repository.calls,
      containsAllInOrder(['patchCard 100', 'patchCard 110']),
    );
  });

  test('a failed change is rolled back with an error', () async {
    final repository = FakeTodoRepository();
    final cubit = await _ready(repository);
    repository.failure = NetworkException('нет сети');
    final ok = await cubit.setCompleted(cubit.card('100'), completed: true);
    expect(ok, isFalse);
    expect(cubit.card('100').completed, isFalse);
    expect(cubit.state.error, contains('нет сети'));
  });

  test('cards move between columns and reorder inside one', () async {
    final repository = FakeTodoRepository();
    final cubit = await _ready(repository);
    await cubit.dropCard('101', 10, 0);
    expect(repository.calls.last, 'reorderCards [101, 100]');
    expect(cubit.ids(10), ['101', '100']);

    await cubit.dropCard('100', 11, 0);
    expect(cubit.ids(10), ['101']);
    expect(cubit.ids(11), ['100', '110']);

    cubit.setSort(11, TodoSort.az);
    final calls = repository.calls.length;
    await cubit.dropCard('110', 11, 0);
    expect(repository.calls.length, calls);
  });

  test('calendar cards move locally and can be archived', () async {
    final repository = FakeTodoRepository()
      ..events = [
        todoEvent('a', DateTime(2026, 3, 11, 14)),
        todoEvent('old', DateTime(2026, 3, 10, 9)),
      ];
    final cubit = await _ready(repository);
    expect(cubit.ids(10).first, 'cal-a');
    await cubit.dropCard('cal-a', 12, 0);
    expect(cubit.ids(12), ['cal-a']);
    expect(repository.overrides, {'a': 12});

    await cubit.archiveCard(cubit.card('cal-a'));
    expect(cubit.ids(12), isEmpty);
    final archive = cubit.state.archive(todoNow);
    expect([
      for (final i in archive) i.card.id,
    ], unorderedEquals(['102', 'cal-a', 'cal-old']));
    await cubit.restoreCard(archive.firstWhere((i) => i.card.id == 'cal-a'));
    expect(cubit.ids(12), ['cal-a']);
    await cubit.deleteArchivedCard(
      cubit.state.archive(todoNow).firstWhere((i) => i.card.id == 'cal-old'),
    );
    expect(cubit.state.archive(todoNow).single.card.id, '102');
  });

  test('restoring from an archived column uses the first one', () async {
    final board = sampleBoard();
    final repository = FakeTodoRepository(
      board: board.copyWith(
        columns: [
          ...board.columns.take(3),
          const TodoColumn(
            id: 13,
            title: 'Старый',
            archived: true,
            cards: [TodoCard(id: '130', title: 'Из старого', archived: true)],
          ),
        ],
      ),
    );
    final cubit = await _ready(repository);
    await cubit.restoreCard(
      cubit.state.archive(todoNow).firstWhere((i) => i.card.id == '130'),
    );
    expect(cubit.ids(10), contains('130'));
  });

  test('a new card is created with its files', () async {
    final repository = FakeTodoRepository();
    final cubit = await _ready(repository);
    const file = TodoLocalFile(path: 'a', name: 'a.pdf', size: 10);
    final id = await cubit.addCard(12, ' Новая ', files: [file]);
    expect(cubit.card(id!).title, 'Новая');
    expect(repository.calls.last, 'attach a.pdf');

    const big = TodoLocalFile(
      path: 'b',
      name: 'b.zip',
      size: todoMaxFileBytes + 1,
    );
    expect(await cubit.addCard(12, 'Ещё', files: [big]), isNull);
    expect(cubit.state.error, contains('больше 15 МБ'));
    expect(repository.calls.last, 'attach a.pdf');
  });

  test('a created label is attached to the card', () async {
    final cubit = await _ready(FakeTodoRepository());
    await cubit.createLabel(cubit.card('110'), 'Новая', '#22c55e');
    expect(cubit.card('110').labels.single.title, 'Новая');
    await cubit.toggleLabel(cubit.card('110'), cubit.card('110').labels.single);
    expect(cubit.card('110').labels, isEmpty);
  });

  test('viewers collapse columns only for themselves', () async {
    final repository = FakeTodoRepository(board: sampleBoard(role: 'viewer'));
    final cubit = await _ready(repository);
    final column = cubit.state.board!.columns.first;
    await cubit.toggleCollapsed(column);
    expect(cubit.state.isCollapsed(column), isTrue);
    expect(repository.calls, isNot(contains('patchColumn 10')));
  });

  test('boards are created, switched and deleted', () async {
    final repository = FakeTodoRepository();
    final cubit = await _ready(repository);
    cubit.setSearch('договор');
    expect(await cubit.createBoard(const TodoBoardDraft(title: 'Б')), isNull);
    final created = cubit.state.board!.id;
    expect(cubit.state.search, isEmpty);
    expect(repository.calls, contains('create Б #0ea5e9 []'));

    await cubit.openBoard(1);
    expect(cubit.state.board!.id, 1);
    expect(await cubit.deleteBoard(), isTrue);
    expect(cubit.state.board!.id, created);
  });

  test('the last opened board is restored on this device', () async {
    final repository = FakeTodoRepository();
    repository.store[2] = TodoBoard(id: 2, title: 'Вторая', role: 'owner');
    final memory = FakeTodoViewMemory();
    TodoCubit create() {
      final cubit = TodoCubit(
        repository: repository,
        memory: memory,
        clock: () => todoNow,
      );
      addTearDown(cubit.close);
      return cubit;
    }

    final first = create();
    await first.load();
    expect(first.state.board!.id, 1);
    await first.openBoard(2);
    expect(memory.boardId, 2);

    final second = create();
    await second.load();
    expect(second.state.board!.id, 2);

    repository.store.remove(2);
    final third = create();
    await third.load();
    expect(third.state.board!.id, 1);
  });

  test('import accepts only json files', () async {
    final cubit = await _ready(FakeTodoRepository());
    const image = TodoLocalFile(path: 'a', name: 'a.png', size: 1);
    expect(await cubit.importBoard(image), isFalse);
    expect(cubit.state.error, contains('JSON'));
    const json = TodoLocalFile(path: 'a', name: 'a.JSON', size: 1);
    expect(await cubit.importBoard(json), isTrue);
    expect(cubit.state.board!.id, 77);
  });

  test(
    'only pending invites are shown and accepting opens the board',
    () async {
      TodoInvite invite(int id, String status) => TodoInvite(
        id: id,
        boardId: 5,
        boardTitle: 'Чужая',
        role: 'editor',
        status: status,
      );
      final repository = FakeTodoRepository()
        ..pendingInvites = [invite(1, 'pending'), invite(2, 'accepted')];
      final cubit = await _ready(repository);
      expect(cubit.state.invites.single.id, 1);
      expect(await cubit.acceptInvite(cubit.state.invites.single), isNull);
      expect(cubit.state.invites, isEmpty);
      expect(cubit.state.board!.id, 5);
    },
  );

  test('start dates live in the session and due dates on the server', () async {
    final repository = FakeTodoRepository();
    final cubit = await _ready(repository);
    cubit.setStart(cubit.card('110'), DateTime(2026, 3, 1));
    expect(cubit.state.startDates['110'], DateTime(2026, 3, 1));
    expect(repository.calls, isNot(contains('patchCard 110')));
    await cubit.setDue(cubit.card('100'), null);
    expect(cubit.card('100').dueAt, isNull);
  });
}
