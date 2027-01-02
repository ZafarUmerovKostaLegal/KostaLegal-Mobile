import 'dart:math' as math;

import 'package:intl/intl.dart';

import 'todo_models.dart';

const int todoMaxFileBytes = 15 * 1024 * 1024;

const todoLabelColors = [
  '#ef4444',
  '#f97316',
  '#f59e0b',
  '#22c55e',
  '#14b8a6',
  '#4f46e5',
  '#6366f1',
  '#a855f7',
  '#ec4899',
  '#64748b',
];

const _boardColors = ['#4f46e5', '#0ea5e9', '#22c55e', '#eab308', '#ec4899'];

String todoBoardColorFor(int boardsCount) =>
    _boardColors[boardsCount % _boardColors.length];

enum TodoSort { board, az, za, newest, oldest, doneLast }

String? normalizeTodoRole(String? role) {
  final value = role?.trim().toLowerCase() ?? '';
  return value.isEmpty ? null : value;
}

class TodoAccess {
  TodoAccess(String? role) : _role = normalizeTodoRole(role);

  final String? _role;

  bool get isViewer => _role == 'viewer';
  bool get isParticipant => _role == 'participant';
  bool get isOwner => _role == 'owner';
  bool get canEditStructure => isOwner || _role == 'editor';
  bool get canEditCards => !isViewer;
  bool get canDeleteBoard => isOwner;
}

bool canRenameTodoBoard(String? role) =>
    normalizeTodoRole(role) == null || TodoAccess(role).canEditStructure;

int? preferredTodoBoard(TodoBoardsList list, {int? remembered}) {
  if (list.items.isEmpty) return null;
  final ids = {for (final b in list.items) b.id};
  if (ids.contains(remembered)) return remembered;
  if (ids.contains(list.lastSelectedId)) return list.lastSelectedId;
  if (ids.contains(list.currentId)) return list.currentId;
  return list.items.first.id;
}

int? todoBoardAfterDelete(TodoBoardsList list, int deletedId) =>
    preferredTodoBoard(
      TodoBoardsList(
        items: [
          for (final b in list.items)
            if (b.id != deletedId) b,
        ],
        currentId: list.currentId,
        lastSelectedId: list.lastSelectedId,
      ),
    );

String normalizeTodoSearch(String value) =>
    value.trim().toLowerCase().replaceAll('ё', 'е');

bool todoCardMatches(TodoCard card, String normalizedQuery) {
  if (normalizedQuery.isEmpty) return true;
  return normalizeTodoSearch(
    [
      card.title,
      card.description,
      for (final l in card.labels) l.title,
    ].join('\n'),
  ).contains(normalizedQuery);
}

class TodoColumnView {
  const TodoColumnView({
    required this.column,
    required this.all,
    required this.cards,
  });

  final TodoColumn column;
  final List<TodoCard> all;
  final List<TodoCard> cards;

  int get done => all.where((c) => c.completed).length;
}

List<TodoColumnView> buildTodoColumns({
  required TodoBoard board,
  required Map<int, List<TodoCard>> calendarCards,
  Map<String, int> calendarColumns = const {},
  Map<int, TodoSort> sorts = const {},
  Set<int> hideCompleted = const {},
  String search = '',
}) {
  final columns = board.activeColumns;
  final ids = {for (final c in columns) c.id};
  final calendar = {for (final id in ids) id: <TodoCard>[]};
  for (final c in columns) {
    for (final card in calendarCards[c.id] ?? const <TodoCard>[]) {
      final target = calendarColumns[card.calendarEventId];
      calendar[ids.contains(target) ? target : c.id]!.add(card);
    }
  }
  final query = normalizeTodoSearch(search);
  return [
    for (final c in columns)
      _columnView(
        c,
        [...calendar[c.id]!, ...c.activeCards],
        sort: sorts[c.id] ?? TodoSort.board,
        hideCompleted: hideCompleted.contains(c.id),
        query: query,
      ),
  ];
}

TodoColumnView _columnView(
  TodoColumn column,
  List<TodoCard> all, {
  required TodoSort sort,
  required bool hideCompleted,
  required String query,
}) => TodoColumnView(
  column: column,
  all: all,
  cards: sortTodoCards([
    for (final c in all)
      if (!(hideCompleted && c.completed) && todoCardMatches(c, query)) c,
  ], sort),
);

List<TodoCard> sortTodoCards(List<TodoCard> cards, TodoSort sort) {
  if (sort == TodoSort.board) return cards;
  int compare(TodoCard a, TodoCard b) => switch (sort) {
    TodoSort.board => 0,
    TodoSort.az => _compareText(a.title, b.title),
    TodoSort.za => _compareText(b.title, a.title),
    TodoSort.newest => _sortTime(b).compareTo(_sortTime(a)),
    TodoSort.oldest => _sortTime(a).compareTo(_sortTime(b)),
    TodoSort.doneLast => (a.completed ? 1 : 0) - (b.completed ? 1 : 0),
  };
  final indexed = cards.indexed.toList()
    ..sort((a, b) {
      final order = compare(a.$2, b.$2);
      return order != 0 ? order : a.$1 - b.$1;
    });
  return [for (final (_, card) in indexed) card];
}

int _compareText(String a, String b) =>
    normalizeTodoSearch(a).compareTo(normalizeTodoSearch(b));

int _sortTime(TodoCard c) =>
    c.createdAt?.millisecondsSinceEpoch ??
    (c.fromCalendar ? c.dueAt?.millisecondsSinceEpoch : null) ??
    c.serverId;

int todoManualPosition(
  List<TodoCard> displayed,
  List<TodoCard> manual,
  int insertIndex,
) {
  final ids = {for (final c in manual) c.id};
  return displayed
      .take(insertIndex.clamp(0, displayed.length))
      .where((c) => ids.contains(c.id))
      .length;
}

List<int>? todoOrderAfterDrop({
  required List<TodoCard> displayed,
  required List<TodoCard> manual,
  required String cardId,
  required int insertIndex,
}) {
  final manualIds = {for (final c in manual) c.id};
  if (!manualIds.contains(cardId)) return null;
  final firstManual = displayed.indexWhere((c) => manualIds.contains(c.id));
  final ids = [
    for (final c in displayed)
      if (c.id != cardId) c.id,
  ];
  final index = math.max(insertIndex, math.max(firstManual, 0));
  ids.insert(index.clamp(0, ids.length), cardId);
  final next = [
    for (final id in ids)
      if (manualIds.contains(id)) int.parse(id),
  ];
  final previous = [for (final c in manual) c.serverId];
  if (next.length != previous.length) return null;
  for (var i = 0; i < next.length; i++) {
    if (next[i] != previous[i]) return next;
  }
  return null;
}

TodoBoard moveTodoCard(
  TodoBoard board, {
  required String cardId,
  required int toColumnId,
  required int position,
}) {
  TodoCard? moved;
  for (final column in board.columns) {
    for (final card in column.cards) {
      if (card.id == cardId) moved = card;
    }
  }
  final card = moved;
  if (card == null) return board;
  return board.copyWith(
    columns: [
      for (final column in board.columns)
        column.copyWith(
          cards: column.id == toColumnId
              ? _insertActive(
                  [
                    for (final c in column.cards)
                      if (c.id != cardId) c,
                  ],
                  card,
                  position,
                )
              : [
                  for (final c in column.cards)
                    if (c.id != cardId) c,
                ],
        ),
    ],
  );
}

List<TodoCard> _insertActive(List<TodoCard> cards, TodoCard card, int at) {
  final active = [
    for (final c in cards)
      if (!c.archived) c,
  ];
  active.insert(at.clamp(0, active.length), card);
  return [...active, ...cards.where((c) => c.archived)];
}

TodoBoard reorderTodoCards(TodoBoard board, int columnId, List<int> order) {
  final rank = {for (final (i, id) in order.indexed) '$id': i};
  return updateTodoColumn(
    board,
    columnId,
    (column) => column.copyWith(
      cards: [...column.cards]
        ..sort(
          (a, b) => (rank[a.id] ?? order.length).compareTo(
            rank[b.id] ?? order.length,
          ),
        ),
    ),
  );
}

TodoBoard swapTodoColumns(TodoBoard board, int firstId, int secondId) {
  final columns = [...board.columns];
  final a = columns.indexWhere((c) => c.id == firstId);
  final b = columns.indexWhere((c) => c.id == secondId);
  if (a < 0 || b < 0) return board;
  final first = columns[a];
  columns[a] = columns[b];
  columns[b] = first;
  return board.copyWith(columns: columns);
}

TodoBoard updateTodoColumn(
  TodoBoard board,
  int columnId,
  TodoColumn Function(TodoColumn) change,
) => board.copyWith(
  columns: [for (final c in board.columns) c.id == columnId ? change(c) : c],
);

TodoBoard updateTodoCard(
  TodoBoard board,
  String cardId,
  TodoCard Function(TodoCard) change,
) => board.copyWith(
  columns: [
    for (final column in board.columns)
      column.copyWith(
        cards: [for (final c in column.cards) c.id == cardId ? change(c) : c],
      ),
  ],
);

TodoCard? newestTodoCard(TodoBoard board, int columnId) {
  TodoCard? best;
  for (final column in board.columns) {
    if (column.id != columnId) continue;
    for (final card in column.cards) {
      if (best == null || card.serverId > best.serverId) best = card;
    }
  }
  return best;
}

class TodoArchivedCard {
  const TodoArchivedCard({
    required this.card,
    required this.columnId,
    required this.columnTitle,
    this.date,
  });

  final TodoCard card;
  final int? columnId;
  final String columnTitle;
  final DateTime? date;
}

List<TodoArchivedCard> archivedTodoCards(
  TodoBoard board,
  List<TodoCard> expiredEvents,
) {
  final columns = board.activeColumns;
  final fallback = columns.isEmpty ? null : columns.first;
  return [
    for (final column in board.columns)
      for (final card in column.cards)
        if (card.archived)
          TodoArchivedCard(
            card: card,
            columnId: column.id,
            columnTitle: column.title,
            date: card.createdAt,
          ),
    for (final card in expiredEvents)
      TodoArchivedCard(
        card: card,
        columnId: fallback?.id,
        columnTitle: fallback?.title ?? 'Outlook',
        date: card.dueAt,
      ),
  ];
}

class TodoCalendarSplit {
  const TodoCalendarSplit({this.byColumn = const {}, this.expired = const []});

  final Map<int, List<TodoCard>> byColumn;
  final List<TodoCard> expired;
}

const _slotTitles = ['сегодня', 'на этой неделе', 'позже'];

TodoColumn? _slotColumn(int slot, List<TodoColumn> columns) {
  for (final c in columns) {
    if (c.title.trim().toLowerCase() == _slotTitles[slot]) return c;
  }
  return slot < columns.length ? columns[slot] : null;
}

TodoCalendarSplit splitTodoCalendar(
  List<TodoCalendarEvent> events,
  List<TodoColumn> columns,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final weekStart = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
  final byColumn = <int, List<TodoCard>>{};
  final expired = <(DateTime, TodoCard)>[];
  for (final event in events) {
    final card = TodoCard(
      id: 'cal-${event.id}',
      title: event.title,
      description: event.body,
      dueAt: event.start,
      calendarEventId: event.id,
      calendarTime: todoEventTime(event),
    );
    final end = event.end ?? event.start;
    if (end.isBefore(now)) {
      expired.add((end, card.copyWith(completed: true)));
      continue;
    }
    final slot = !event.start.isBefore(today) && event.start.isBefore(tomorrow)
        ? 0
        : !event.start.isBefore(weekStart) && event.start.isBefore(weekEnd)
        ? 1
        : 2;
    final column = _slotColumn(slot, columns);
    if (column != null) (byColumn[column.id] ??= []).add(card);
  }
  for (final cards in byColumn.values) {
    cards.sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
  }
  expired.sort((a, b) => b.$1.compareTo(a.$1));
  return TodoCalendarSplit(
    byColumn: byColumn,
    expired: [for (final (_, card) in expired) card],
  );
}

String todoEventTime(TodoCalendarEvent event) {
  final format = DateFormat('HH:mm');
  final end = event.end;
  return [
    format.format(event.start),
    if (end != null) format.format(end),
  ].join(' – ');
}

bool todoEventOnDay(TodoCalendarEvent event, DateTime day) {
  final start = DateTime(day.year, day.month, day.day);
  final end = DateTime(day.year, day.month, day.day + 1);
  return event.start.isBefore(end) && event.effectiveEnd.isAfter(start);
}

bool todoEventInHour(TodoCalendarEvent event, DateTime day, int hour) {
  final start = DateTime(day.year, day.month, day.day, hour);
  final end = DateTime(day.year, day.month, day.day, hour + 1);
  return event.start.isBefore(end) && event.effectiveEnd.isAfter(start);
}

({DateTime from, DateTime to}) todoCalendarRange(DateTime month, DateTime now) {
  final view = DateTime(month.year, month.month);
  final current = DateTime(now.year, now.month);
  final first = view.isBefore(current) ? view : current;
  final last = view.isAfter(current) ? view : current;
  return (
    from: DateTime(first.year, first.month - 1),
    to: DateTime(last.year, last.month + 2),
  );
}

List<DateTime> todoMonthGrid(DateTime month) {
  final first = DateTime(month.year, month.month);
  final offset = first.weekday - 1;
  return [
    for (var i = 0; i < 42; i++)
      DateTime(month.year, month.month, 1 - offset + i),
  ];
}

bool sameTodoDay(DateTime? a, DateTime? b) =>
    a != null &&
    b != null &&
    a.year == b.year &&
    a.month == b.month &&
    a.day == b.day;

const todoMonths = [
  'Январь',
  'Февраль',
  'Март',
  'Апрель',
  'Май',
  'Июнь',
  'Июль',
  'Август',
  'Сентябрь',
  'Октябрь',
  'Ноябрь',
  'Декабрь',
];

const todoWeekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

const _shortMonths = [
  'янв',
  'фев',
  'мар',
  'апр',
  'мая',
  'июн',
  'июл',
  'авг',
  'сен',
  'окт',
  'ноя',
  'дек',
];

String todoShortDate(DateTime d) => '${d.day} ${_shortMonths[d.month - 1]}';

String todoInitial(String label) {
  final text = label.trim();
  if (text.isEmpty) return '?';
  final letter = RegExp(r'\p{L}', unicode: true).firstMatch(text);
  return (letter?.group(0) ?? text[0]).toUpperCase();
}

String todoInitials(String label) {
  final parts = label.trim().split(RegExp(r'\s+'));
  if (parts.first.isEmpty) return '?';
  if (parts.length == 1) {
    return parts.first
        .substring(0, math.min(2, parts.first.length))
        .toUpperCase();
  }
  return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
}

bool isHiddenTodoPerson(TodoPerson person) {
  final email = person.email.trim().toLowerCase();
  if (email.isNotEmpty &&
      const {'admin', 'info'}.contains(email.split('@').first)) {
    return true;
  }
  return normalizeTodoSearch(person.name).replaceAll(RegExp(r'\s+'), ' ') ==
      'главный администратор';
}

List<TodoPerson> filterTodoPeople(
  List<TodoPerson> people,
  String query, {
  Set<int> exclude = const {},
}) {
  final q = normalizeTodoSearch(query);
  return [
    for (final p in people)
      if (!p.unavailable &&
          !exclude.contains(p.id) &&
          (q.isEmpty ||
              normalizeTodoSearch(
                '${p.name} ${p.email} ${p.position} ${p.id}',
              ).contains(q)))
        p,
  ]..sort((a, b) => _compareText(a.label, b.label));
}

String todoRoleLabel(String role) => switch (normalizeTodoRole(role)) {
  'owner' => 'Владелец',
  'editor' => 'Редактор',
  'viewer' => 'Просмотр',
  'participant' => 'Участник задач',
  _ => role,
};
