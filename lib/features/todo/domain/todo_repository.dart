import 'dart:typed_data';

import 'todo_models.dart';

abstract class TodoRepository {
  Future<TodoBoardsList> boards();
  Future<TodoBoard> board(int boardId);
  Future<TodoBoard> currentBoard();
  Future<void> selectBoard(int boardId);
  Future<TodoBoard> createBoard(TodoBoardDraft draft);
  Future<TodoBoard> renameBoard(int boardId, String title);
  Future<void> deleteBoard(int boardId);
  Future<TodoBoard> uploadBackground(int boardId, TodoLocalFile file);
  Future<TodoBoard> removeBackground(int boardId);
  Future<TodoExport> exportBoard(int boardId);
  Future<TodoBoard> importBoard(TodoLocalFile file);

  Future<TodoBoard> createLabel(int boardId, String title, String color);

  Future<TodoBoard> createColumn(int boardId, String title);
  Future<TodoBoard> patchColumn(
    int boardId,
    int columnId,
    TodoColumnPatch patch,
  );
  Future<TodoBoard> deleteColumn(int boardId, int columnId);
  Future<TodoBoard> reorderColumns(int boardId, List<int> columnIds);

  Future<TodoBoard> createCard(int boardId, int columnId, String title);
  Future<TodoBoard> patchCard(int boardId, int cardId, TodoCardPatch patch);
  Future<TodoBoard> deleteCard(int boardId, int cardId);
  Future<TodoBoard> reorderCards(int boardId, int columnId, List<int> cardIds);

  Future<TodoBoard> addCheckItem(int boardId, int cardId, String title);
  Future<TodoBoard> setCheckItemDone(
    int boardId,
    int cardId,
    int itemId, {
    required bool done,
  });
  Future<TodoBoard> deleteCheckItem(int boardId, int cardId, int itemId);

  Future<TodoBoard> uploadAttachment(
    int boardId,
    int cardId,
    TodoLocalFile file,
  );
  Future<TodoBoard> deleteAttachment(int boardId, int cardId, int attachmentId);
  Future<TodoBoard> addComment(int boardId, int cardId, String body);
  Future<Uint8List> media(String path);

  Future<List<TodoInvite>> invites();
  Future<TodoBoard> acceptInvite(int inviteId);
  Future<void> declineInvite(int inviteId);

  Future<List<TodoMember>> members(int boardId);
  Future<List<TodoMember>> addMembers(
    int boardId, {
    required List<int> userIds,
    required String role,
    required bool instant,
  });
  Future<List<TodoMember>> setMemberRole(int boardId, int userId, String role);
  Future<List<TodoMember>> removeMember(int boardId, int userId);

  Future<List<TodoPerson>> people();
  Future<List<TodoPerson>> publicPeople(List<int> ids);

  Future<TodoCalendarStatus> calendarStatus();
  Future<String> calendarConnectUrl();
  Future<List<TodoCalendarEvent>> calendarEvents(DateTime from, DateTime to);
  Future<void> createCalendarEvent(TodoEventDraft draft);
  Future<Map<String, int>> calendarColumns();
  Future<void> saveCalendarColumns(Map<String, int> value);
}

class TodoCalendarDisconnected implements Exception {
  const TodoCalendarDisconnected();

  @override
  String toString() => 'Календарь не подключён';
}
