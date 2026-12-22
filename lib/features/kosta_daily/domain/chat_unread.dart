import 'entities/chat_entities.dart';

int sumChatUnreadTotal(Iterable<ChatRoom> rooms, {bool countMuted = false}) {
  var sum = 0;
  for (final room in rooms) {
    if (!countMuted && room.isMuted) continue;
    sum += room.unreadCount < 0 ? 0 : room.unreadCount;
  }
  return sum;
}
