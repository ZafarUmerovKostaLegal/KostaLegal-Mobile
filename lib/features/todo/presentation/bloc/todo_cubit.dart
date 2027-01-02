import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/todo_logic.dart';
import '../../domain/todo_models.dart';
import '../../domain/todo_repository.dart';
import '../../domain/todo_view_memory.dart';
import 'todo_state.dart';

export 'todo_state.dart';

typedef _Change = TodoBoard Function(TodoBoard board);

class TodoCubit extends Cubit<TodoState> {
  TodoCubit({
    required TodoRepository repository,
    this.memory,
    DateTime Function()? clock,
  }) : _repo = repository,
       now = clock ?? DateTime.now,
       super(const TodoState());

  final TodoRepository _repo;
  final TodoViewMemory? memory;
  final DateTime Function() now;

  TodoBoard? _server;
  final _pending = <_Change>[];
  final _media = <String, Future<Uint8List>>{};
  Future<void> _queue = Future.value();
  int _opening = 0;
  int _calendarRequest = 0;

  void _emit(TodoState next) {
    if (!isClosed) emit(next);
  }

  void _show() {
    final server = _server;
    _emit(
      state.copyWith(
        board: () => server == null
            ? null
            : _pending.fold<TodoBoard>(
                server,
                (board, change) => change(board),
              ),
        saving: _pending.isNotEmpty,
      ),
    );
  }

  String _message(Object error) =>
      error is String ? error : userErrorText(error);

  void _fail(Object error) =>
      _emit(state.copyWith(error: () => _message(error)));

  void clearError() => _emit(state.copyWith(error: () => null));

  Future<void> load() async {
    _emit(state.copyWith(load: TodoLoad.loading, loadError: () => null));
    unawaited(loadPeople());
    unawaited(loadInvites());
    unawaited(loadCalendar());
    await _loadBoards();
  }

  Future<void> _loadBoards() async {
    final request = ++_opening;
    try {
      final boards = await _repo.boards();
      if (request != _opening) return;
      _emit(state.copyWith(boards: boards));
      final id = preferredTodoBoard(boards, remembered: memory?.boardId);
      final board = id == null
          ? await _repo.currentBoard()
          : await _repo.board(id);
      if (request != _opening) return;
      _adopt(board);
      if (id == null) await _refreshBoards();
    } catch (e) {
      if (request != _opening) return;
      _emit(state.copyWith(load: TodoLoad.error, loadError: () => _message(e)));
    }
  }

  void _adopt(TodoBoard board) {
    final switched = _server?.id != board.id;
    _server = board;
    if (switched) {
      memory?.rememberBoard(board.id);
      _pending.clear();
      _emit(
        state.copyWith(
          search: '',
          sorts: const {},
          hideCompleted: const {},
          localCollapsed: const {},
        ),
      );
    }
    _show();
    _emit(state.copyWith(load: TodoLoad.ready, loadError: () => null));
    unawaited(_resolvePeople(board));
  }

  Future<void> refresh() async {
    unawaited(loadInvites());
    unawaited(loadCalendar());
    final id = _server?.id;
    if (id == null) return _loadBoards();
    final request = _opening;
    try {
      final board = await _repo.board(id);
      if (request != _opening || _pending.isNotEmpty) return;
      _adopt(board);
      await _refreshBoards();
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _refreshBoards() async {
    try {
      final boards = await _repo.boards();
      _emit(state.copyWith(boards: boards));
    } catch (_) {}
  }

  Future<void> loadPeople() async {
    _emit(state.copyWith(peopleLoading: true));
    try {
      final people = await _repo.people();
      _emit(
        state.copyWith(
          peopleLoading: false,
          people: {
            ...state.people,
            for (final p in people)
              if (!isHiddenTodoPerson(p)) p.id: p,
          },
        ),
      );
    } catch (_) {
      _emit(state.copyWith(peopleLoading: false));
    }
  }

  Future<void> _resolve(Iterable<int> ids) async {
    final missing = {
      for (final id in ids)
        if (id > 0 && !state.people.containsKey(id)) id,
    };
    if (missing.isEmpty) return;
    try {
      final found = await _repo.publicPeople(missing.toList());
      _emit(
        state.copyWith(
          people: {
            for (final p in found)
              p.id: TodoPerson(
                id: p.id,
                name: p.name,
                email: p.email,
                position: p.position,
                unavailable: true,
              ),
            ...state.people,
          },
        ),
      );
    } catch (_) {}
  }

  Future<void> _resolvePeople(TodoBoard board) => _resolve([
    for (final column in board.columns)
      for (final card in column.cards) ...[
        ...card.participantIds,
        for (final c in card.comments) c.userId,
      ],
  ]);

  Future<bool> _commit(
    Future<TodoBoard> Function(int boardId) send, {
    _Change? optimistic,
  }) async {
    final board = _server;
    if (board == null) return false;
    TodoBoard change(TodoBoard value) => optimistic?.call(value) ?? value;
    _pending.add(change);
    _show();
    final completer = Completer<bool>();
    _queue = _queue.then((_) async {
      try {
        final next = await send(board.id);
        _pending.remove(change);
        if (_server?.id == board.id) _server = next;
        _show();
        completer.complete(true);
      } catch (e) {
        _pending.remove(change);
        _show();
        if (_server?.id == board.id) _fail(e);
        completer.complete(false);
      }
    });
    return completer.future;
  }

  Future<bool> openBoard(int boardId) async {
    if (_server?.id == boardId) return true;
    final request = ++_opening;
    _emit(state.copyWith(load: TodoLoad.loading, loadError: () => null));
    try {
      final board = await _repo.board(boardId);
      if (request != _opening) return false;
      _adopt(board);
      unawaited(_select(boardId));
      return true;
    } catch (e) {
      if (request != _opening) return false;
      _emit(
        state.copyWith(
          load: _server == null ? TodoLoad.error : TodoLoad.ready,
          loadError: () => _server == null ? _message(e) : null,
          error: () => _message(e),
        ),
      );
      return false;
    }
  }

  Future<void> _select(int boardId) async {
    try {
      await _repo.selectBoard(boardId);
    } catch (_) {}
    await _refreshBoards();
  }

  Future<void> _enter(TodoBoard board) async {
    _opening++;
    _adopt(board);
    await _select(board.id);
  }

  Future<String?> createBoard(TodoBoardDraft draft) => _guard(
    () async => _enter(
      await _repo.createBoard(
        TodoBoardDraft(
          title: draft.title,
          shared: draft.shared,
          color: todoBoardColorFor(state.boards.items.length),
          memberIds: draft.memberIds,
          addInstantly: draft.addInstantly,
        ),
      ),
    ),
  );

  Future<String?> _guard(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } catch (e) {
      return _message(e);
    }
  }

  Future<void> renameBoard(int boardId, String title) async {
    final text = title.trim();
    if (text.isEmpty) return;
    if (boardId == _server?.id) {
      if (text == _server?.title) return;
      await _commit(
        (id) => _repo.renameBoard(id, text),
        optimistic: (b) => b.copyWith(title: text),
      );
    } else {
      final error = await _guard(() => _repo.renameBoard(boardId, text));
      if (error != null) return _fail(error);
    }
    await _refreshBoards();
  }

  Future<bool> deleteBoard() async {
    final id = _server?.id;
    if (id == null) return false;
    final next = todoBoardAfterDelete(state.boards, id);
    final error = await _guard(() => _repo.deleteBoard(id));
    if (error != null) {
      _fail(error);
      return false;
    }
    _server = null;
    _pending.clear();
    await _refreshBoards();
    if (next == null) {
      await _loadBoards();
    } else {
      await openBoard(next);
    }
    return true;
  }

  bool _tooLarge(TodoLocalFile file) {
    if (file.size <= todoMaxFileBytes) return false;
    _fail('Файл «${file.name}» больше 15 МБ');
    return true;
  }

  Future<bool> uploadBackground(TodoLocalFile file) async {
    if (_tooLarge(file)) return false;
    final ok = await _commit((id) => _repo.uploadBackground(id, file));
    if (ok) await _refreshBoards();
    return ok;
  }

  Future<void> removeBackground() async {
    if (await _commit(_repo.removeBackground)) await _refreshBoards();
  }

  Future<TodoExport?> exportBoard() async {
    final id = _server?.id;
    if (id == null) return null;
    try {
      return await _repo.exportBoard(id);
    } catch (e) {
      _fail(e);
      return null;
    }
  }

  Future<bool> importBoard(TodoLocalFile file) async {
    if (!file.name.toLowerCase().endsWith('.json')) {
      _fail('Выберите JSON-файл (экспорт Kosta или Trello)');
      return false;
    }
    if (_tooLarge(file)) return false;
    final error = await _guard(
      () async => _enter(await _repo.importBoard(file)),
    );
    if (error != null) _fail(error);
    return error == null;
  }

  void setSearch(String value) => _emit(state.copyWith(search: value));

  void setSort(int columnId, TodoSort sort) =>
      _emit(state.copyWith(sorts: {...state.sorts, columnId: sort}));

  void toggleHideCompleted(int columnId) {
    final next = {...state.hideCompleted};
    if (!next.remove(columnId)) next.add(columnId);
    _emit(state.copyWith(hideCompleted: next));
  }

  Future<void> toggleCollapsed(TodoColumn column) async {
    final next = !state.isCollapsed(column);
    if (!state.access.canEditStructure) {
      _emit(
        state.copyWith(
          localCollapsed: {...state.localCollapsed, column.id: next},
        ),
      );
      return;
    }
    await _patchColumn(column.id, TodoColumnPatch(collapsed: next));
  }

  Future<bool> _patchColumn(int columnId, TodoColumnPatch patch) => _commit(
    (id) => _repo.patchColumn(id, columnId, patch),
    optimistic: (b) => updateTodoColumn(
      b,
      columnId,
      (c) => c.copyWith(
        title: patch.title,
        collapsed: patch.collapsed,
        archived: patch.archived,
      ),
    ),
  );

  Future<bool> addColumn(String title) =>
      _commit((id) => _repo.createColumn(id, title.trim()));

  Future<bool> renameColumn(int columnId, String title) =>
      _patchColumn(columnId, TodoColumnPatch(title: title.trim()));

  Future<bool> setColumnArchived(int columnId, {required bool archived}) =>
      _patchColumn(columnId, TodoColumnPatch(archived: archived));

  Future<bool> deleteColumn(int columnId) => _commit(
    (id) => _repo.deleteColumn(id, columnId),
    optimistic: (b) => b.copyWith(
      columns: [
        for (final c in b.columns)
          if (c.id != columnId) c,
      ],
    ),
  );

  Future<void> swapColumns(int firstId, int secondId) async {
    final board = state.board;
    if (board == null || firstId == secondId) return;
    final order = [
      for (final c in swapTodoColumns(board, firstId, secondId).columns) c.id,
    ];
    await _commit(
      (id) => _repo.reorderColumns(id, order),
      optimistic: (b) => swapTodoColumns(b, firstId, secondId),
    );
  }

  Future<String?> addCard(
    int columnId,
    String title, {
    List<TodoLocalFile> files = const [],
  }) async {
    if (files.any(_tooLarge)) return null;
    final ok = await _commit(
      (id) => _repo.createCard(id, columnId, title.trim()),
    );
    if (!ok) return null;
    final card = newestTodoCard(_server!, columnId);
    if (card == null) return null;
    for (final file in files) {
      await addAttachment(card, file);
    }
    return card.id;
  }

  Future<bool> _patchCard(
    TodoCard card,
    TodoCardPatch patch,
    TodoCard Function(TodoCard) change,
  ) async {
    if (card.fromCalendar) return false;
    return _commit(
      (id) => _repo.patchCard(id, card.serverId, patch),
      optimistic: (b) => updateTodoCard(b, card.id, change),
    );
  }

  Future<bool> setCompleted(TodoCard card, {required bool completed}) =>
      _patchCard(
        card,
        TodoCardPatch(completed: completed),
        (c) => c.copyWith(completed: completed),
      );

  Future<bool> renameCard(TodoCard card, String title) => _patchCard(
    card,
    TodoCardPatch(title: title.trim()),
    (c) => c.copyWith(title: title.trim()),
  );

  Future<bool> setDescription(TodoCard card, String text) => _patchCard(
    card,
    TodoCardPatch(description: text.trim()),
    (c) => c.copyWith(description: text.trim()),
  );

  Future<bool> setDue(TodoCard card, DateTime? value) => _patchCard(
    card,
    TodoCardPatch(dueAt: () => value),
    (c) => c.copyWith(dueAt: () => value),
  );

  void setStart(TodoCard card, DateTime? value) {
    final next = {...state.startDates}..remove(card.id);
    if (value != null) next[card.id] = value;
    _emit(state.copyWith(startDates: next));
  }

  Future<bool> toggleLabel(TodoCard card, TodoLabel label) {
    final has = card.labels.any((l) => l.id == label.id);
    final labels = [
      for (final l in card.labels)
        if (l.id != label.id && l.id > 0) l,
      if (!has) label,
    ];
    return _patchCard(
      card,
      TodoCardPatch(labelIds: [for (final l in labels) l.id]),
      (c) => c.copyWith(labels: labels),
    );
  }

  Future<bool> createLabel(TodoCard card, String title, String color) async {
    final known = {
      for (final l in _server?.labels ?? const <TodoLabel>[]) l.id,
    };
    final ok = await _commit(
      (id) => _repo.createLabel(id, title.trim(), color),
    );
    final created = _server?.labels
        .where((l) => !known.contains(l.id))
        .firstOrNull;
    final current = state.card(card.id, now());
    if (!ok || created == null || current == null) return ok;
    return toggleLabel(current, created);
  }

  Future<bool> toggleParticipant(TodoCard card, int userId) {
    final ids = [
      for (final id in card.participantIds)
        if (id != userId) id,
      if (!card.participantIds.contains(userId)) userId,
    ];
    return _patchCard(
      card,
      TodoCardPatch(participantIds: ids),
      (c) => c.copyWith(participantIds: ids),
    );
  }

  Future<bool> addCheckItem(TodoCard card, String title) =>
      _commit((id) => _repo.addCheckItem(id, card.serverId, title.trim()));

  Future<bool> toggleCheckItem(TodoCard card, TodoCheckItem item) => _commit(
    (id) =>
        _repo.setCheckItemDone(id, card.serverId, item.id, done: !item.done),
    optimistic: (b) => updateTodoCard(
      b,
      card.id,
      (c) => c.copyWith(
        checklist: [
          for (final i in c.checklist)
            i.id == item.id
                ? TodoCheckItem(
                    id: i.id,
                    title: i.title,
                    done: !item.done,
                    position: i.position,
                  )
                : i,
        ],
      ),
    ),
  );

  Future<bool> deleteCheckItem(TodoCard card, TodoCheckItem item) => _commit(
    (id) => _repo.deleteCheckItem(id, card.serverId, item.id),
    optimistic: (b) => updateTodoCard(
      b,
      card.id,
      (c) => c.copyWith(
        checklist: [
          for (final i in c.checklist)
            if (i.id != item.id) i,
        ],
      ),
    ),
  );

  Future<bool> addAttachment(TodoCard card, TodoLocalFile file) async {
    if (_tooLarge(file)) return false;
    return _commit((id) => _repo.uploadAttachment(id, card.serverId, file));
  }

  Future<bool> deleteAttachment(TodoCard card, TodoAttachment attachment) =>
      _commit((id) => _repo.deleteAttachment(id, card.serverId, attachment.id));

  Future<bool> addComment(TodoCard card, String text) async {
    final ok = await _commit(
      (id) => _repo.addComment(id, card.serverId, text.trim()),
    );
    final board = _server;
    if (ok && board != null) unawaited(_resolvePeople(board));
    return ok;
  }

  Future<Uint8List> media(String path) => _media.putIfAbsent(path, () async {
    try {
      return await _repo.media(path);
    } catch (_) {
      _media.remove(path);
      rethrow;
    }
  });

  Future<void> moveCard(TodoCard card, int columnId) async {
    final views = state.columns(now());
    final target = views.where((v) => v.column.id == columnId).firstOrNull;
    if (target == null) return;
    await dropCard(card.id, columnId, target.cards.length);
  }

  Future<void> dropCard(String cardId, int columnId, int insertIndex) async {
    final at = now();
    final card = state.card(cardId, at);
    final from = state.columnOf(cardId, at);
    final target = state
        .columns(at)
        .where((v) => v.column.id == columnId)
        .firstOrNull;
    if (card == null || from == null || target == null) return;
    if (card.fromCalendar) {
      if (from == columnId) return;
      final next = {...state.calendarColumns, card.calendarEventId!: columnId};
      _emit(state.copyWith(calendarColumns: next));
      await _repo.saveCalendarColumns(next);
      return;
    }
    final manual = target.column.activeCards;
    if (from == columnId) {
      final sorted =
          (state.sorts[columnId] ?? TodoSort.board) != TodoSort.board ||
          state.hideCompleted.contains(columnId) ||
          state.search.trim().isNotEmpty;
      if (sorted) return;
      final order = todoOrderAfterDrop(
        displayed: target.cards,
        manual: manual,
        cardId: cardId,
        insertIndex: insertIndex,
      );
      if (order == null) return;
      await _commit(
        (id) => _repo.reorderCards(id, columnId, order),
        optimistic: (b) => reorderTodoCards(b, columnId, order),
      );
      return;
    }
    final position = target.cards.length == target.all.length
        ? todoManualPosition(target.cards, manual, insertIndex)
        : manual.length;
    await _commit(
      (id) => _repo.patchCard(
        id,
        card.serverId,
        TodoCardPatch(columnId: columnId, position: position),
      ),
      optimistic: (b) => moveTodoCard(
        b,
        cardId: cardId,
        toColumnId: columnId,
        position: position,
      ),
    );
  }

  Future<bool> archiveCard(TodoCard card) async {
    final event = card.calendarEventId;
    if (event != null) {
      _emit(state.copyWith(archivedEvents: {...state.archivedEvents, event}));
      return true;
    }
    return _patchCard(
      card,
      const TodoCardPatch(archived: true),
      (c) => c.copyWith(archived: true),
    );
  }

  Future<void> archiveColumnCards(int columnId) async {
    final view = state
        .columns(now())
        .where((v) => v.column.id == columnId)
        .firstOrNull;
    for (final card in view?.all ?? const <TodoCard>[]) {
      if (!await archiveCard(card)) return;
    }
  }

  Future<bool> restoreCard(TodoArchivedCard item) async {
    final event = item.card.calendarEventId;
    if (event != null) {
      _emit(
        state.copyWith(
          archivedEvents: {...state.archivedEvents}..remove(event),
        ),
      );
      return true;
    }
    final columns = state.board?.activeColumns ?? const <TodoColumn>[];
    if (columns.isEmpty) {
      _fail('На доске нет ни одной колонки');
      return false;
    }
    final home = columns.any((c) => c.id == item.columnId)
        ? item.columnId!
        : columns.first.id;
    return _commit(
      (id) => _repo.patchCard(
        id,
        item.card.serverId,
        TodoCardPatch(
          archived: false,
          columnId: home == item.columnId ? null : home,
        ),
      ),
    );
  }

  Future<bool> deleteArchivedCard(TodoArchivedCard item) async {
    final event = item.card.calendarEventId;
    if (event != null) {
      _emit(state.copyWith(dismissedEvents: {...state.dismissedEvents, event}));
      return true;
    }
    return _commit((id) => _repo.deleteCard(id, item.card.serverId));
  }

  Future<void> clearArchive() async {
    for (final item in state.archive(now())) {
      if (!await deleteArchivedCard(item)) return;
    }
  }

  Future<void> loadInvites() async {
    try {
      final invites = await _repo.invites();
      _emit(
        state.copyWith(
          invites: [
            for (final i in invites)
              if (i.pending) i,
          ],
        ),
      );
    } catch (_) {}
  }

  Future<String?> acceptInvite(TodoInvite invite) => _guard(() async {
    final board = await _repo.acceptInvite(invite.id);
    _dropInvite(invite);
    await _enter(board);
  });

  Future<String?> declineInvite(TodoInvite invite) => _guard(() async {
    await _repo.declineInvite(invite.id);
    _dropInvite(invite);
  });

  void _dropInvite(TodoInvite invite) => _emit(
    state.copyWith(
      invites: [
        for (final i in state.invites)
          if (i.id != invite.id) i,
      ],
    ),
  );

  Future<List<TodoMember>> members() => _withNames(_repo.members(_server!.id));

  Future<List<TodoMember>> addMembers({
    required List<int> userIds,
    required String role,
    required bool instant,
  }) => _withNames(
    _repo.addMembers(
      _server!.id,
      userIds: userIds,
      role: role,
      instant: instant,
    ),
  );

  Future<List<TodoMember>> setMemberRole(int userId, String role) =>
      _withNames(_repo.setMemberRole(_server!.id, userId, role));

  Future<List<TodoMember>> removeMember(int userId) =>
      _withNames(_repo.removeMember(_server!.id, userId));

  Future<List<TodoMember>> _withNames(Future<List<TodoMember>> request) async {
    final members = await request;
    unawaited(_resolve([for (final m in members) m.userId]));
    return members;
  }

  Future<void> loadCalendar() async {
    final request = ++_calendarRequest;
    final month = state.plannerMonth ?? now();
    _emit(
      state.copyWith(
        calendarLoading: true,
        calendarError: () => null,
        plannerMonth: DateTime(month.year, month.month),
      ),
    );
    try {
      final columns = await _repo.calendarColumns();
      final status = await _repo.calendarStatus();
      if (request != _calendarRequest) return;
      final range = todoCalendarRange(month, now());
      final events = status.connected
          ? await _repo.calendarEvents(range.from, range.to)
          : const <TodoCalendarEvent>[];
      if (request != _calendarRequest) return;
      _emit(
        state.copyWith(
          calendarConnected: status.connected,
          calendarLoading: false,
          calendarColumns: columns,
          events: events,
        ),
      );
    } on TodoCalendarDisconnected {
      if (request != _calendarRequest) return;
      _emit(
        state.copyWith(
          calendarConnected: false,
          calendarLoading: false,
          events: const [],
        ),
      );
    } catch (e) {
      if (request != _calendarRequest) return;
      _emit(
        state.copyWith(
          calendarLoading: false,
          calendarError: () => _message(e),
        ),
      );
    }
  }

  Future<void> showMonth(DateTime month) {
    _emit(state.copyWith(plannerMonth: DateTime(month.year, month.month)));
    return loadCalendar();
  }

  Future<String?> calendarConnectUrl() async {
    try {
      return await _repo.calendarConnectUrl();
    } catch (e) {
      _emit(state.copyWith(calendarError: () => _message(e)));
      return null;
    }
  }

  Future<String?> createEvent(TodoEventDraft draft) => _guard(() async {
    await _repo.createCalendarEvent(draft);
    unawaited(loadCalendar());
  });
}
