import '../../domain/chat_timeline.dart';
import '../../domain/entities/chat_entities.dart';
import '../../domain/repositories/chat_repository.dart';
import 'kosta_daily_event.dart';
import 'kosta_daily_state.dart';

KostaDailyReady applyChatInbound(
  KostaDailyReady state,
  KostaDailyWsInbound event,
) {
  switch (event.kind) {
    case ChatWsKind.pins:
      if (state.activeRoomId == event.roomId && event.pins != null) {
        return state.copyWith(pins: event.pins);
      }
      return state;
    case ChatWsKind.roomDeleted:
      final rooms = [
        for (final room in state.rooms)
          if (room.id != event.roomId) room,
      ];
      final clearActive = state.activeRoomId == event.roomId;
      return state.copyWith(
        rooms: sortChatRooms(rooms),
        clearActiveRoom: clearActive,
        messages: clearActive ? const [] : null,
        pins: clearActive ? const ChatPins() : null,
        members: clearActive ? const [] : null,
      );
    case ChatWsKind.roomUpdated:
      if (event.room == null) return state;
      final rooms = [
        for (final room in state.rooms)
          if (room.id == event.roomId) event.room! else room,
      ];
      final has = rooms.any((r) => r.id == event.roomId);
      return state.copyWith(
        rooms: sortChatRooms(has ? rooms : [...rooms, event.room!]),
      );
    case ChatWsKind.membersChanged:
    case ChatWsKind.keysChanged:
      return state;
    case ChatWsKind.reaction:
    case ChatWsKind.message:
      break;
  }

  final isActive = state.activeRoomId == event.roomId;
  final message = event.message;
  if (event.isReactionUpdate || message == null) {
    return isActive
        ? state.copyWith(
            messages: applyThreadInbound(
              state.messages,
              event,
              meId: state.meId,
            ),
          )
        : state;
  }
  final rooms = [
    for (final room in state.rooms)
      if (room.id == event.roomId)
        updateRoomActivity(
          room,
          message,
          isActive: isActive,
          countAsUnread:
              !event.deleted &&
              !event.edited &&
              !message.isDeleted &&
              message.authorUserId != state.meId &&
              message.id > (room.lastMessage?.id ?? 0),
          deleted: event.deleted || message.isDeleted,
        )
      else
        room,
  ];
  return state.copyWith(
    rooms: sortChatRooms(rooms),
    messages: isActive
        ? applyThreadInbound(state.messages, event, meId: state.meId)
        : null,
  );
}

List<ChatMessage> applyThreadInbound(
  List<ChatMessage> messages,
  KostaDailyWsInbound event, {
  required int meId,
}) {
  if (event.isReactionUpdate) {
    return updateChatMessage(
      messages,
      event.messageId!,
      (message) => message.copyWith(reactions: event.reactions),
    );
  }
  final message = event.message;
  if (message == null) return messages;
  if (event.deleted || message.isDeleted) {
    return updateChatMessage(
      messages,
      message.id,
      (message) => message.copyWith(isDeleted: true),
    );
  }
  final previous = messages.where((m) => m.id == message.id).firstOrNull;
  if (previous == null &&
      messages.isNotEmpty &&
      message.id < messages.first.id) {
    return messages;
  }
  return mergeMessagesSorted(messages, [
    reconcileMessage(message, meId: meId, previous: previous),
  ]);
}
