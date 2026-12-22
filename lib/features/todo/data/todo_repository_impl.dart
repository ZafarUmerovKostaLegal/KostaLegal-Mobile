import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/todo_models.dart';
import '../domain/todo_repository.dart';
import 'todo_parsers.dart';

const _base = '/api/v1/todos';
const _calendar = '$_base/calendar';
const _calendarColumnsKey = 'todoCalendarColumnOverrides';

class TodoRepositoryImpl implements TodoRepository {
  TodoRepositoryImpl({
    required ApiClient apiClient,
    required SharedPreferences preferences,
  }) : _api = apiClient,
       _prefs = preferences;

  final ApiClient _api;
  final SharedPreferences _prefs;

  Object? _json(String body) => body.trim().isEmpty ? null : jsonDecode(body);

  Map<String, dynamic> _map(String body) {
    final decoded = _json(body);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : const {};
  }

  TodoBoard _board(String body) {
    final json = _map(body);
    if (json['id'] == null) {
      throw const ServerException('Сервер не вернул доску');
    }
    return parseTodoBoard(json);
  }

  String _b(int boardId) => '$_base/boards/$boardId';
  String _card(int boardId, int cardId) => '${_b(boardId)}/cards/$cardId';

  @override
  Future<TodoBoardsList> boards() async =>
      parseTodoBoards(_map((await _api.get('$_base/boards')).body));

  @override
  Future<TodoBoard> board(int boardId) async =>
      _board((await _api.get(_b(boardId))).body);

  @override
  Future<TodoBoard> currentBoard() async =>
      _board((await _api.get('$_base/boards/current')).body);

  @override
  Future<void> selectBoard(int boardId) =>
      _api.put('$_base/boards/current', body: {'boardId': boardId});

  @override
  Future<TodoBoard> createBoard(TodoBoardDraft draft) async => _board(
    (await _api.post(
      '$_base/boards',
      body: {
        'title': draft.title,
        'visibility': draft.shared ? 'shared' : 'personal',
        'color': ?draft.color,
        if (draft.shared && draft.memberIds.isNotEmpty) ...{
          'memberUserIds': draft.memberIds,
          'instantAddMembers': draft.addInstantly,
        },
      },
    )).body,
  );

  @override
  Future<TodoBoard> renameBoard(int boardId, String title) async =>
      _board((await _api.patch(_b(boardId), body: {'title': title})).body);

  @override
  Future<void> deleteBoard(int boardId) => _api.delete(_b(boardId));

  @override
  Future<TodoBoard> uploadBackground(int boardId, TodoLocalFile file) =>
      _upload('${_b(boardId)}/background', file);

  Future<TodoBoard> _upload(String path, TodoLocalFile file) async => _board(
    (await _api.multipart(
      'POST',
      path,
      fields: const {},
      fileField: 'file',
      filePath: file.path,
      fileName: file.name,
    )).body,
  );

  @override
  Future<TodoBoard> removeBackground(int boardId) async =>
      _board((await _api.delete('${_b(boardId)}/background')).body);

  @override
  Future<TodoExport> exportBoard(int boardId) async {
    final res = await _api.getBinary('${_b(boardId)}/export');
    return TodoExport(
      name: todoExportName(res.headers['content-disposition'], boardId),
      bytes: res.bodyBytes,
    );
  }

  @override
  Future<TodoBoard> importBoard(TodoLocalFile file) =>
      _upload('$_base/boards/import', file);

  @override
  Future<TodoBoard> createLabel(
    int boardId,
    String title,
    String color,
  ) async => _board(
    (await _api.post(
      '${_b(boardId)}/labels',
      body: {'title': title, 'color': color},
    )).body,
  );

  @override
  Future<TodoBoard> createColumn(int boardId, String title) async => _board(
    (await _api.post('${_b(boardId)}/columns', body: {'title': title})).body,
  );

  @override
  Future<TodoBoard> patchColumn(
    int boardId,
    int columnId,
    TodoColumnPatch patch,
  ) async => _board(
    (await _api.patch(
      '${_b(boardId)}/columns/$columnId',
      body: {
        'title': ?patch.title,
        'isCollapsed': ?patch.collapsed,
        'isArchived': ?patch.archived,
      },
    )).body,
  );

  @override
  Future<TodoBoard> deleteColumn(int boardId, int columnId) async =>
      _board((await _api.delete('${_b(boardId)}/columns/$columnId')).body);

  @override
  Future<TodoBoard> reorderColumns(int boardId, List<int> columnIds) async =>
      _board(
        (await _api.put(
          '${_b(boardId)}/columns/reorder',
          body: {'ordered_column_ids': columnIds},
        )).body,
      );

  @override
  Future<TodoBoard> createCard(int boardId, int columnId, String title) async =>
      _board(
        (await _api.post(
          '${_b(boardId)}/columns/$columnId/cards',
          body: {'title': title},
        )).body,
      );

  @override
  Future<TodoBoard> patchCard(
    int boardId,
    int cardId,
    TodoCardPatch patch,
  ) async {
    final dueAt = patch.dueAt;
    return _board(
      (await _api.patch(
        _card(boardId, cardId),
        body: {
          'title': ?patch.title,
          'body': ?patch.description,
          'columnId': ?patch.columnId,
          'position': ?patch.position,
          if (dueAt != null) 'dueAt': dueAt()?.toUtc().toIso8601String(),
          'isCompleted': ?patch.completed,
          'isArchived': ?patch.archived,
          'labelIds': ?patch.labelIds,
          'participantUserIds': ?patch.participantIds,
        },
      )).body,
    );
  }

  @override
  Future<TodoBoard> deleteCard(int boardId, int cardId) async =>
      _board((await _api.delete(_card(boardId, cardId))).body);

  @override
  Future<TodoBoard> reorderCards(
    int boardId,
    int columnId,
    List<int> cardIds,
  ) async => _board(
    (await _api.put(
      '${_b(boardId)}/columns/$columnId/cards/reorder',
      body: {'orderedCardIds': cardIds},
    )).body,
  );

  @override
  Future<TodoBoard> addCheckItem(int boardId, int cardId, String title) async =>
      _board(
        (await _api.post(
          '${_card(boardId, cardId)}/checklist/items',
          body: {'title': title},
        )).body,
      );

  @override
  Future<TodoBoard> setCheckItemDone(
    int boardId,
    int cardId,
    int itemId, {
    required bool done,
  }) async => _board(
    (await _api.patch(
      '${_card(boardId, cardId)}/checklist/items/$itemId',
      body: {'isDone': done},
    )).body,
  );

  @override
  Future<TodoBoard> deleteCheckItem(
    int boardId,
    int cardId,
    int itemId,
  ) async => _board(
    (await _api.delete(
      '${_card(boardId, cardId)}/checklist/items/$itemId',
    )).body,
  );

  @override
  Future<TodoBoard> uploadAttachment(
    int boardId,
    int cardId,
    TodoLocalFile file,
  ) => _upload('${_card(boardId, cardId)}/attachments', file);

  @override
  Future<TodoBoard> deleteAttachment(
    int boardId,
    int cardId,
    int attachmentId,
  ) async => _board(
    (await _api.delete(
      '${_card(boardId, cardId)}/attachments/$attachmentId',
    )).body,
  );

  @override
  Future<TodoBoard> addComment(int boardId, int cardId, String body) async =>
      _board(
        (await _api.post(
          '${_card(boardId, cardId)}/comments',
          body: {'body': body},
        )).body,
      );

  @override
  Future<Uint8List> media(String path) async =>
      (await _api.getBinary(path)).bodyBytes;

  @override
  Future<List<TodoInvite>> invites() async =>
      parseTodoInvites(_json((await _api.get('$_base/invites')).body));

  @override
  Future<TodoBoard> acceptInvite(int inviteId) async =>
      _board((await _api.post('$_base/invites/$inviteId/accept')).body);

  @override
  Future<void> declineInvite(int inviteId) =>
      _api.post('$_base/invites/$inviteId/decline');

  @override
  Future<List<TodoMember>> members(int boardId) async =>
      parseTodoMembers(_json((await _api.get('${_b(boardId)}/members')).body));

  @override
  Future<List<TodoMember>> addMembers(
    int boardId, {
    required List<int> userIds,
    required String role,
    required bool instant,
  }) async {
    await _api.post(
      '${_b(boardId)}/members',
      body: {'userIds': userIds, 'role': role, 'instant': instant},
    );
    return members(boardId);
  }

  @override
  Future<List<TodoMember>> setMemberRole(
    int boardId,
    int userId,
    String role,
  ) async {
    await _api.patch('${_b(boardId)}/members/$userId', body: {'role': role});
    return members(boardId);
  }

  @override
  Future<List<TodoMember>> removeMember(int boardId, int userId) async {
    await _api.delete('${_b(boardId)}/members/$userId');
    return members(boardId);
  }

  @override
  Future<List<TodoPerson>> people() async =>
      parseTodoPeople(_json((await _api.get('/api/v1/users/colleagues')).body));

  @override
  Future<List<TodoPerson>> publicPeople(List<int> ids) async {
    if (ids.isEmpty) return const [];
    final res = await _api.get(
      '/api/v1/users/public',
      queryParameters: {
        'ids': ids.take(200).join(','),
        'include_archived': 'true',
      },
    );
    return parseTodoPeople(_json(res.body));
  }

  @override
  Future<TodoCalendarStatus> calendarStatus() async {
    final res = await _api.get(
      '$_calendar/status',
      allowErrorStatuses: {403, 503},
    );
    if (res.statusCode >= 400) {
      return const TodoCalendarStatus(connected: false);
    }
    final json = _map(res.body);
    final detail = json['detail'];
    return TodoCalendarStatus(
      connected: json['connected'] == true,
      detail: detail is String && detail.trim().isNotEmpty ? detail : null,
    );
  }

  @override
  Future<String> calendarConnectUrl() async {
    final url = _map((await _api.get('$_calendar/connect')).body)['url'];
    if (url is String && url.trim().isNotEmpty) return url.trim();
    throw const ServerException('Не удалось подключить календарь');
  }

  @override
  Future<List<TodoCalendarEvent>> calendarEvents(
    DateTime from,
    DateTime to,
  ) async {
    final res = await _api.get(
      '$_calendar/events',
      queryParameters: {
        'start': from.toUtc().toIso8601String(),
        'end': to.toUtc().toIso8601String(),
      },
      allowErrorStatuses: {403, 503},
    );
    if (res.statusCode >= 400) throw const TodoCalendarDisconnected();
    return parseTodoEvents(_json(res.body));
  }

  @override
  Future<void> createCalendarEvent(TodoEventDraft draft) => _api.post(
    '$_calendar/events',
    body: {
      'subject': draft.subject,
      'start': draft.start.toUtc().toIso8601String(),
      'end': draft.end.toUtc().toIso8601String(),
      if (draft.body.isNotEmpty) 'body': draft.body,
    },
  );

  @override
  Future<Map<String, int>> calendarColumns() async {
    final raw = _prefs.getString(_calendarColumnsKey);
    if (raw == null) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      return {
        for (final e in decoded.entries)
          if (e.value is int) '${e.key}': e.value as int,
      };
    } on FormatException {
      return const {};
    }
  }

  @override
  Future<void> saveCalendarColumns(Map<String, int> value) =>
      _prefs.setString(_calendarColumnsKey, jsonEncode(value));
}
