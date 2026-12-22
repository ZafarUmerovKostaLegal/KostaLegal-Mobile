import 'chat_timeline.dart';
import 'entities/chat_entities.dart';
import 'repositories/chat_repository.dart';

class ChatNames {
  const ChatNames(this._directory);

  final ChatDirectory _directory;

  Future<Map<int, String>> lookup({
    required int meId,
    Iterable<ChatRoom> rooms = const [],
    Iterable<ChatMessage> messages = const [],
    Map<int, String> known = const {},
  }) async {
    final ids = <int>{};
    for (final room in rooms) {
      final other = dmOtherUserId(room, meId);
      if (other != null) ids.add(other);
      final last = room.lastMessage;
      if (last != null) ids.add(last.authorUserId);
    }
    for (final message in messages) {
      ids.add(message.authorUserId);
      final reply = message.replyTo;
      if (reply != null) ids.add(reply.authorUserId);
    }
    ids.removeWhere((id) => id <= 0 || id == meId || known.containsKey(id));
    if (ids.isEmpty) return const {};
    try {
      return await _directory.resolveDisplayNames(ids.toList());
    } catch (_) {
      return const {};
    }
  }
}
