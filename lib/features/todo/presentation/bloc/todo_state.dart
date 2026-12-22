import 'package:equatable/equatable.dart';

import '../../domain/todo_logic.dart';
import '../../domain/todo_models.dart';

enum TodoLoad { loading, ready, error }

class TodoState extends Equatable {
  const TodoState({
    this.load = TodoLoad.loading,
    this.loadError,
    this.error,
    this.board,
    this.boards = const TodoBoardsList(),
    this.saving = false,
    this.invites = const [],
    this.people = const {},
    this.peopleLoading = true,
    this.calendarConnected = false,
    this.calendarLoading = true,
    this.calendarError,
    this.events = const [],
    this.calendarColumns = const {},
    this.archivedEvents = const {},
    this.dismissedEvents = const {},
    this.plannerMonth,
    this.sorts = const {},
    this.hideCompleted = const {},
    this.localCollapsed = const {},
    this.startDates = const {},
    this.search = '',
  });

  final TodoLoad load;
  final String? loadError;
  final String? error;
  final TodoBoard? board;
  final TodoBoardsList boards;
  final bool saving;
  final List<TodoInvite> invites;
  final Map<int, TodoPerson> people;
  final bool peopleLoading;
  final bool calendarConnected;
  final bool calendarLoading;
  final String? calendarError;
  final List<TodoCalendarEvent> events;
  final Map<String, int> calendarColumns;
  final Set<String> archivedEvents;
  final Set<String> dismissedEvents;
  final DateTime? plannerMonth;
  final Map<int, TodoSort> sorts;
  final Set<int> hideCompleted;
  final Map<int, bool> localCollapsed;
  final Map<String, DateTime> startDates;
  final String search;

  TodoAccess get access => TodoAccess(board?.role);

  TodoCalendarSplit calendarSplit(DateTime now) => board == null
      ? const TodoCalendarSplit()
      : splitTodoCalendar(
          [
            for (final e in events)
              if (!dismissedEvents.contains(e.id) &&
                  !archivedEvents.contains(e.id))
                e,
          ],
          board!.activeColumns,
          now,
        );

  List<TodoColumnView> columns(DateTime now) => board == null
      ? const []
      : buildTodoColumns(
          board: board!,
          calendarCards: calendarSplit(now).byColumn,
          calendarColumns: calendarColumns,
          sorts: sorts,
          hideCompleted: hideCompleted,
          search: search,
        );

  List<TodoArchivedCard> archive(DateTime now) {
    final board = this.board;
    if (board == null) return const [];
    final stored = splitTodoCalendar(
      [
        for (final e in events)
          if (archivedEvents.contains(e.id) && !dismissedEvents.contains(e.id))
            e,
      ],
      board.activeColumns,
      now,
    );
    return archivedTodoCards(board, [
      for (final cards in stored.byColumn.values) ...cards,
      ...stored.expired,
      ...calendarSplit(now).expired,
    ]);
  }

  int archiveCount(DateTime now) =>
      archive(now).length + (board?.archivedColumns.length ?? 0);

  bool isCollapsed(TodoColumn column) =>
      localCollapsed[column.id] ?? column.collapsed;

  TodoPerson person(int id) => people[id] ?? TodoPerson(id: id);

  TodoCard? card(String id, DateTime now) {
    for (final column in board?.columns ?? const <TodoColumn>[]) {
      for (final card in column.cards) {
        if (card.id == id) return card;
      }
    }
    for (final cards in calendarSplit(now).byColumn.values) {
      for (final card in cards) {
        if (card.id == id) return card;
      }
    }
    return null;
  }

  int? columnOf(String cardId, DateTime now) {
    for (final view in columns(now)) {
      if (view.all.any((c) => c.id == cardId)) return view.column.id;
    }
    return null;
  }

  TodoState copyWith({
    TodoLoad? load,
    String? Function()? loadError,
    String? Function()? error,
    TodoBoard? Function()? board,
    TodoBoardsList? boards,
    bool? saving,
    List<TodoInvite>? invites,
    Map<int, TodoPerson>? people,
    bool? peopleLoading,
    bool? calendarConnected,
    bool? calendarLoading,
    String? Function()? calendarError,
    List<TodoCalendarEvent>? events,
    Map<String, int>? calendarColumns,
    Set<String>? archivedEvents,
    Set<String>? dismissedEvents,
    DateTime? plannerMonth,
    Map<int, TodoSort>? sorts,
    Set<int>? hideCompleted,
    Map<int, bool>? localCollapsed,
    Map<String, DateTime>? startDates,
    String? search,
  }) => TodoState(
    load: load ?? this.load,
    loadError: loadError == null ? this.loadError : loadError(),
    error: error == null ? this.error : error(),
    board: board == null ? this.board : board(),
    boards: boards ?? this.boards,
    saving: saving ?? this.saving,
    invites: invites ?? this.invites,
    people: people ?? this.people,
    peopleLoading: peopleLoading ?? this.peopleLoading,
    calendarConnected: calendarConnected ?? this.calendarConnected,
    calendarLoading: calendarLoading ?? this.calendarLoading,
    calendarError: calendarError == null ? this.calendarError : calendarError(),
    events: events ?? this.events,
    calendarColumns: calendarColumns ?? this.calendarColumns,
    archivedEvents: archivedEvents ?? this.archivedEvents,
    dismissedEvents: dismissedEvents ?? this.dismissedEvents,
    plannerMonth: plannerMonth ?? this.plannerMonth,
    sorts: sorts ?? this.sorts,
    hideCompleted: hideCompleted ?? this.hideCompleted,
    localCollapsed: localCollapsed ?? this.localCollapsed,
    startDates: startDates ?? this.startDates,
    search: search ?? this.search,
  );

  @override
  List<Object?> get props => [
    load,
    loadError,
    error,
    board,
    boards,
    saving,
    invites,
    people,
    peopleLoading,
    calendarConnected,
    calendarLoading,
    calendarError,
    events,
    calendarColumns,
    archivedEvents,
    dismissedEvents,
    plannerMonth,
    sorts,
    hideCompleted,
    localCollapsed,
    startDates,
    search,
  ];
}
