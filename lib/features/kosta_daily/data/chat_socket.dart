import '../domain/entities/chat_entities.dart';

abstract interface class ChatSocket {
  Stream<ChatWsEvent> get events;
  Future<void> connect();
  Future<void> disconnect();
}

sealed class ChatWsEvent {
  const ChatWsEvent();
}

class ChatWsConnected extends ChatWsEvent {
  const ChatWsConnected({this.userId});
  final int? userId;
}

class ChatWsMessageEvent extends ChatWsEvent {
  const ChatWsMessageEvent({
    required this.roomId,
    required this.message,
    this.edited = false,
    this.deleted = false,
  });

  final int roomId;
  final ChatMessage message;
  final bool edited;
  final bool deleted;
}

class ChatWsReactionEvent extends ChatWsEvent {
  const ChatWsReactionEvent({
    required this.roomId,
    required this.messageId,
    required this.reactions,
  });

  final int roomId;
  final int messageId;
  final List<ChatReaction> reactions;
}

class ChatWsPinsEvent extends ChatWsEvent {
  const ChatWsPinsEvent({required this.roomId, required this.pins});

  final int roomId;
  final ChatPins pins;
}

class ChatWsRoomEvent extends ChatWsEvent {
  const ChatWsRoomEvent({
    required this.roomId,
    this.room,
    this.deleted = false,
  });

  final int roomId;
  final ChatRoom? room;
  final bool deleted;
}

class ChatWsMembersEvent extends ChatWsEvent {
  const ChatWsMembersEvent({required this.roomId});

  final int roomId;
}

class ChatWsKeysEvent extends ChatWsEvent {
  const ChatWsKeysEvent();
}

class ChatWsDeviceEvent extends ChatWsEvent {
  const ChatWsDeviceEvent();
}

class ChatWsError extends ChatWsEvent {
  const ChatWsError(this.message);
  final String message;
}
