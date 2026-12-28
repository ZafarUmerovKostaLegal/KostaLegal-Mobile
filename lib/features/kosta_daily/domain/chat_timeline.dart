import 'entities/chat_entities.dart';

int _compareActivity(ChatMessage? a, ChatMessage? b) {
  final at = a?.createdAt?.millisecondsSinceEpoch ?? 0;
  final bt = b?.createdAt?.millisecondsSinceEpoch ?? 0;
  return at.compareTo(bt);
}

int _compareMessages(ChatMessage a, ChatMessage b) {
  final byTime = _compareActivity(a, b);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}

List<ChatMessage> mergeMessagesSorted(
  List<ChatMessage> existing,
  List<ChatMessage> incoming,
) {
  final byId = {
    for (final message in existing) message.id: message,
    for (final message in incoming) message.id: message,
  };
  return byId.values.toList()..sort(_compareMessages);
}

ChatMessage reconcileMessage(
  ChatMessage incoming, {
  required int meId,
  ChatMessage? previous,
}) {
  if (incoming.isDeleted) return incoming;
  final poll = incoming.poll?.seenBy(meId, previous: previous?.poll);
  final checklist = incoming.checklist?.seenBy(
    meId,
    authorId: incoming.authorUserId,
  );
  return keepMessageDetails(
    incoming.copyWith(poll: poll, checklist: checklist),
    previous,
  );
}

ChatMessage keepMessageDetails(ChatMessage incoming, ChatMessage? previous) {
  if (previous == null || incoming.isDeleted) return incoming;
  return incoming.copyWith(
    poll: incoming.poll ?? previous.poll,
    checklist: incoming.checklist ?? previous.checklist,
    replyTo: incoming.replyTo ?? previous.replyTo,
    reactions: incoming.reactions.isEmpty ? previous.reactions : null,
  );
}

List<ChatRoom> sortChatRooms(List<ChatRoom> rooms) {
  return [...rooms]..sort((a, b) {
    if (a.isCompanyChannel != b.isCompanyChannel) {
      return a.isCompanyChannel ? -1 : 1;
    }
    return _compareActivity(b.lastMessage, a.lastMessage);
  });
}

ChatRoom updateRoomActivity(
  ChatRoom room,
  ChatMessage message, {
  required bool isActive,
  required bool countAsUnread,
  bool deleted = false,
}) {
  final previous = room.lastMessage;
  final becomesLast =
      previous == null ||
      previous.id == message.id ||
      _compareMessages(previous, message) <= 0;
  return room.copyWith(
    encrypted: room.encrypted || message.cipher != null,
    lastMessage: deleted
        ? (previous?.id == message.id
              ? previous?.copyWith(isDeleted: true)
              : previous)
        : (becomesLast ? message : previous),
    unreadCount: isActive
        ? 0
        : countAsUnread
        ? room.unreadCount + 1
        : room.unreadCount,
  );
}

List<ChatMessage> updateChatMessage(
  List<ChatMessage> messages,
  int id,
  ChatMessage Function(ChatMessage) update,
) => [
  for (final message in messages) message.id == id ? update(message) : message,
];

int? dmOtherUserId(ChatRoom room, int meId) {
  if (room.roomType != 'dm') return null;
  final match = RegExp(r'^DM:(\d+):(\d+)$').firstMatch(room.title.trim());
  if (match == null) return null;
  final first = int.tryParse(match.group(1)!);
  final second = int.tryParse(match.group(2)!);
  if (first == null || second == null) return null;
  if (first == meId) return second;
  return second == meId ? first : second;
}
