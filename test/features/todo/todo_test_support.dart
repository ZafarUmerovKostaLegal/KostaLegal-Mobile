import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/todo/domain/todo_logic.dart';
import 'package:kosta_legal/features/todo/domain/todo_models.dart';
import 'package:kosta_legal/features/todo/domain/todo_repository.dart';
import 'package:kosta_legal/features/todo/domain/todo_view_memory.dart';
import 'package:kosta_legal/features/todo/presentation/bloc/todo_cubit.dart';
import 'package:kosta_legal/features/todo/presentation/pages/todo_page.dart';
import 'package:kosta_legal/features/todo/presentation/todo_files.dart';

final todoNow = DateTime(2026, 3, 11, 10, 30);

TodoBoard sampleBoard({String role = 'owner', String? background}) => TodoBoard(
  id: 1,
  title: 'Проекты по клиентам',
  role: role,
  backgroundPath: background,
  labels: const [
    TodoLabel(id: 1, title: 'Срочно', color: '#ef4444'),
    TodoLabel(id: 2, title: 'Договор', color: '#4f46e5'),
  ],
  columns: [
    TodoColumn(
      id: 10,
      title: 'Сегодня',
      color: '#4f46e5',
      cards: [
        TodoCard(
          id: '100',
          title: 'Подготовить договор аренды',
          description: 'Проверить реквизиты',
          dueAt: DateTime(2026, 3, 12, 18),
          labels: const [TodoLabel(id: 1, title: 'Срочно', color: '#ef4444')],
          checklist: const [
            TodoCheckItem(id: 1, title: 'Реквизиты', done: true),
            TodoCheckItem(id: 2, title: 'Подписи'),
          ],
          participantIds: const [1, 2],
          comments: [
            TodoComment(
              id: 1,
              userId: 2,
              body: 'Жду правки от клиента',
              createdAt: DateTime(2026, 3, 10, 15, 20),
            ),
          ],
        ),
        const TodoCard(id: '101', title: 'Позвонить в банк', completed: true),
        const TodoCard(id: '102', title: 'Архивная задача', archived: true),
      ],
    ),
    const TodoColumn(
      id: 11,
      title: 'На этой неделе',
      color: '#22c55e',
      cards: [TodoCard(id: '110', title: 'Отчёт партнёру')],
    ),
    const TodoColumn(id: 12, title: 'Позже', color: '#eab308'),
    const TodoColumn(id: 13, title: 'Старый список', archived: true),
  ],
);

class FakeTodoViewMemory implements TodoViewMemory {
  @override
  int? boardId;
  final scrolls = <int, TodoScroll>{};

  @override
  void rememberBoard(int boardId) => this.boardId = boardId;

  @override
  TodoScroll scroll(int boardId) => scrolls[boardId] ?? const TodoScroll();

  @override
  void rememberScroll(int boardId, TodoScroll scroll) =>
      scrolls[boardId] = scroll;
}

class FakeTodoRepository implements TodoRepository {
  FakeTodoRepository({TodoBoard? board}) {
    final first = board ?? sampleBoard();
    store[first.id] = first;
  }

  final store = <int, TodoBoard>{};
  final calls = <String>[];
  Object? failure;
  Completer<void>? gate;
  List<TodoInvite> pendingInvites = const [];
  bool connected = true;
  List<TodoCalendarEvent> events = const [];
  Map<String, int> overrides = {};
  List<TodoMember> boardMembers = const [
    TodoMember(userId: 1, role: 'owner'),
    TodoMember(userId: 2, role: 'viewer'),
  ];
  int _nextId = 1000;
  Uint8List? image;

  TodoBoard get only => store.values.first;

  Future<TodoBoard> _do(
    String call,
    int boardId,
    TodoBoard Function(TodoBoard) change,
  ) async {
    calls.add(call);
    await gate?.future;
    final error = failure;
    if (error != null) throw error;
    return store[boardId] = change(store[boardId]!);
  }

  TodoCard _card(int boardId, int cardId) => store[boardId]!.columns
      .expand((c) => c.cards)
      .firstWhere((c) => c.serverId == cardId);

  @override
  Future<TodoBoardsList> boards() async => TodoBoardsList(
    items: [
      for (final b in store.values)
        TodoBoardSummary(
          id: b.id,
          title: b.title,
          color: b.color,
          role: b.role,
          visibility: b.visibility,
        ),
    ],
  );

  @override
  Future<TodoBoard> board(int boardId) async {
    calls.add('board $boardId');
    final error = failure;
    if (error != null) throw error;
    return store[boardId]!;
  }

  @override
  Future<TodoBoard> currentBoard() async {
    calls.add('current');
    return store[50] = const TodoBoard(id: 50, title: 'Моя', role: 'owner');
  }

  @override
  Future<void> selectBoard(int boardId) async => calls.add('select $boardId');

  @override
  Future<TodoBoard> createBoard(TodoBoardDraft draft) async {
    calls.add('create ${draft.title} ${draft.color} ${draft.memberIds}');
    final id = _nextId++;
    return store[id] = TodoBoard(id: id, title: draft.title, role: 'owner');
  }

  @override
  Future<TodoBoard> renameBoard(int boardId, String title) =>
      _do('renameBoard $title', boardId, (b) => b.copyWith(title: title));

  @override
  Future<void> deleteBoard(int boardId) async {
    calls.add('deleteBoard $boardId');
    store.remove(boardId);
  }

  @override
  Future<TodoBoard> uploadBackground(int boardId, TodoLocalFile file) =>
      _do('background', boardId, (b) => b.copyWith(backgroundPath: '/bg'));

  @override
  Future<TodoBoard> removeBackground(int boardId) => _do(
    'clearBackground',
    boardId,
    (b) => TodoBoard(
      id: b.id,
      title: b.title,
      role: b.role,
      labels: b.labels,
      columns: b.columns,
    ),
  );

  @override
  Future<TodoExport> exportBoard(int boardId) async =>
      const TodoExport(name: 'board.json', bytes: [1]);

  @override
  Future<TodoBoard> importBoard(TodoLocalFile file) async {
    calls.add('import ${file.name}');
    return store[77] = const TodoBoard(id: 77, title: 'Импорт', role: 'owner');
  }

  @override
  Future<TodoBoard> createLabel(int boardId, String title, String color) => _do(
    'createLabel $title',
    boardId,
    (b) => TodoBoard(
      id: b.id,
      title: b.title,
      role: b.role,
      columns: b.columns,
      labels: [
        ...b.labels,
        TodoLabel(id: _nextId++, title: title, color: color),
      ],
    ),
  );

  @override
  Future<TodoBoard> createColumn(int boardId, String title) => _do(
    'createColumn $title',
    boardId,
    (b) => b.copyWith(
      columns: [
        ...b.columns,
        TodoColumn(id: _nextId++, title: title),
      ],
    ),
  );

  @override
  Future<TodoBoard> patchColumn(
    int boardId,
    int columnId,
    TodoColumnPatch patch,
  ) => _do(
    'patchColumn $columnId',
    boardId,
    (b) => updateTodoColumn(
      b,
      columnId,
      (c) => c.copyWith(
        title: patch.title,
        collapsed: patch.collapsed,
        archived: patch.archived,
      ),
    ),
  );

  @override
  Future<TodoBoard> deleteColumn(int boardId, int columnId) => _do(
    'deleteColumn $columnId',
    boardId,
    (b) => b.copyWith(
      columns: [
        for (final c in b.columns)
          if (c.id != columnId) c,
      ],
    ),
  );

  @override
  Future<TodoBoard> reorderColumns(int boardId, List<int> columnIds) => _do(
    'reorderColumns $columnIds',
    boardId,
    (b) => b.copyWith(
      columns: [
        for (final id in columnIds) b.columns.firstWhere((c) => c.id == id),
      ],
    ),
  );

  @override
  Future<TodoBoard> createCard(int boardId, int columnId, String title) => _do(
    'createCard $title',
    boardId,
    (b) => updateTodoColumn(
      b,
      columnId,
      (c) => c.copyWith(
        cards: [
          ...c.cards,
          TodoCard(id: '${_nextId++}', title: title),
        ],
      ),
    ),
  );

  @override
  Future<TodoBoard> patchCard(int boardId, int cardId, TodoCardPatch patch) =>
      _do('patchCard $cardId', boardId, (b) {
        var next = updateTodoCard(
          b,
          '$cardId',
          (c) => c.copyWith(
            title: patch.title,
            description: patch.description,
            dueAt: patch.dueAt,
            completed: patch.completed,
            archived: patch.archived,
            participantIds: patch.participantIds,
            labels: patch.labelIds == null
                ? null
                : [
                    for (final l in b.labels)
                      if (patch.labelIds!.contains(l.id)) l,
                  ],
          ),
        );
        if (patch.columnId != null) {
          next = moveTodoCard(
            next,
            cardId: '$cardId',
            toColumnId: patch.columnId!,
            position: patch.position ?? 0,
          );
        }
        return next;
      });

  @override
  Future<TodoBoard> deleteCard(int boardId, int cardId) => _do(
    'deleteCard $cardId',
    boardId,
    (b) => b.copyWith(
      columns: [
        for (final c in b.columns)
          c.copyWith(
            cards: [
              for (final card in c.cards)
                if (card.serverId != cardId) card,
            ],
          ),
      ],
    ),
  );

  @override
  Future<TodoBoard> reorderCards(
    int boardId,
    int columnId,
    List<int> cardIds,
  ) => _do(
    'reorderCards $cardIds',
    boardId,
    (b) => reorderTodoCards(b, columnId, cardIds),
  );

  @override
  Future<TodoBoard> addCheckItem(int boardId, int cardId, String title) => _do(
    'addCheckItem $title',
    boardId,
    (b) => updateTodoCard(
      b,
      '$cardId',
      (c) => c.copyWith(
        checklist: [
          ..._card(boardId, cardId).checklist,
          TodoCheckItem(id: _nextId++, title: title),
        ],
      ),
    ),
  );

  @override
  Future<TodoBoard> setCheckItemDone(
    int boardId,
    int cardId,
    int itemId, {
    required bool done,
  }) => _do(
    'check $itemId $done',
    boardId,
    (b) => updateTodoCard(
      b,
      '$cardId',
      (c) => c.copyWith(
        checklist: [
          for (final i in c.checklist)
            i.id == itemId
                ? TodoCheckItem(id: i.id, title: i.title, done: done)
                : i,
        ],
      ),
    ),
  );

  @override
  Future<TodoBoard> deleteCheckItem(int boardId, int cardId, int itemId) =>
      _do('uncheck $itemId', boardId, (b) => b);

  @override
  Future<TodoBoard> uploadAttachment(
    int boardId,
    int cardId,
    TodoLocalFile file,
  ) => _do('attach ${file.name}', boardId, (b) => b);

  @override
  Future<TodoBoard> deleteAttachment(
    int boardId,
    int cardId,
    int attachmentId,
  ) => _do('detach $attachmentId', boardId, (b) => b);

  @override
  Future<TodoBoard> addComment(int boardId, int cardId, String body) =>
      _do('comment $body', boardId, (b) => b);

  @override
  Future<Uint8List> media(String path) async =>
      image ?? (throw Exception('нет файла'));

  @override
  Future<List<TodoInvite>> invites() async => pendingInvites;

  @override
  Future<TodoBoard> acceptInvite(int inviteId) async {
    calls.add('accept $inviteId');
    return store[5] = const TodoBoard(id: 5, title: 'Чужая', role: 'editor');
  }

  @override
  Future<void> declineInvite(int inviteId) async =>
      calls.add('decline $inviteId');

  @override
  Future<List<TodoMember>> members(int boardId) async => boardMembers;

  @override
  Future<List<TodoMember>> addMembers(
    int boardId, {
    required List<int> userIds,
    required String role,
    required bool instant,
  }) async {
    calls.add('addMembers $userIds $role $instant');
    return boardMembers = [
      ...boardMembers,
      for (final id in userIds) TodoMember(userId: id, role: role),
    ];
  }

  @override
  Future<List<TodoMember>> setMemberRole(
    int boardId,
    int userId,
    String role,
  ) async {
    calls.add('role $userId $role');
    return boardMembers = [
      for (final m in boardMembers)
        m.userId == userId ? TodoMember(userId: userId, role: role) : m,
    ];
  }

  @override
  Future<List<TodoMember>> removeMember(int boardId, int userId) async {
    calls.add('removeMember $userId');
    return boardMembers = [
      for (final m in boardMembers)
        if (m.userId != userId) m,
    ];
  }

  @override
  Future<List<TodoPerson>> people() async => const [
    TodoPerson(id: 1, name: 'Анна Ким', position: 'Юрист'),
    TodoPerson(id: 2, name: 'Борис Ли', position: 'Партнёр'),
    TodoPerson(id: 3, name: 'Вера Цой', position: 'Бухгалтер'),
  ];

  @override
  Future<List<TodoPerson>> publicPeople(List<int> ids) async => [
    for (final id in ids) TodoPerson(id: id, name: 'Бывший $id'),
  ];

  @override
  Future<TodoCalendarStatus> calendarStatus() async =>
      TodoCalendarStatus(connected: connected);

  @override
  Future<String> calendarConnectUrl() async => 'https://example.test/connect';

  @override
  Future<List<TodoCalendarEvent>> calendarEvents(
    DateTime from,
    DateTime to,
  ) async => events;

  @override
  Future<void> createCalendarEvent(TodoEventDraft draft) async =>
      calls.add('event ${draft.subject} ${draft.start.hour}-${draft.end.hour}');

  @override
  Future<Map<String, int>> calendarColumns() async => overrides;

  @override
  Future<void> saveCalendarColumns(Map<String, int> value) async =>
      overrides = value;
}

class FakeTodoFiles extends TodoFiles {
  FakeTodoFiles({this.any = const [], this.json});

  final List<TodoLocalFile> any;
  final TodoLocalFile? json;
  final saved = <String>[];

  @override
  Future<List<TodoLocalFile>> pickAny() async => any;

  @override
  Future<TodoLocalFile?> pickImage() async => null;

  @override
  Future<TodoLocalFile?> pickJson() async => json;

  @override
  Future<bool> save(String name, Uint8List bytes) async {
    saved.add(name);
    return true;
  }
}

TodoCalendarEvent todoEvent(
  String id,
  DateTime start, {
  String subject = 'Встреча',
  int hours = 1,
}) => TodoCalendarEvent(
  id: id,
  start: start,
  end: start.add(Duration(hours: hours)),
  subject: subject,
);

Future<TodoCubit> pumpTodo(
  WidgetTester tester,
  FakeTodoRepository repository, {
  TodoFiles? files,
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.light,
  Widget Function(Widget page)? wrap,
  bool openInvites = false,
  VoidCallback? onBack,
  TodoViewMemory? memory,
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final cubit = TodoCubit(
    repository: repository,
    memory: memory,
    clock: () => todoNow,
  );
  addTearDown(cubit.close);
  final page = Scaffold(
    body: TodoPage(
      files: files ?? FakeTodoFiles(),
      openInvites: openInvites,
      onBack: onBack,
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.light ? AppTheme.light : AppTheme.dark,
      home: BlocProvider.value(value: cubit, child: page),
      builder: wrap == null ? null : (_, child) => wrap(child!),
    ),
  );
  await tester.pumpAndSettle();
  return cubit;
}
