import 'dart:convert';

import '../domain/entities/chat_entities.dart';
import 'chat_parsers.dart';
import 'chat_socket.dart';

ChatWsEvent? decodeChatWsFrame(Object? data) {
  try {
    final raw = data is String ? jsonDecode(data) : data;
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final type = map['type'];
    final payload = map['payload'];
    final roomId =
        _id(map, 'room_id', 'roomId') ??
        (payload is Map ? _id(payload, 'room_id', 'roomId') : null);

    switch (type) {
      case 'connected':
        return ChatWsConnected(userId: _id(map, 'user_id', 'userId'));
      case 'message':
      case 'message_edited':
      case 'message_deleted':
      case 'poll_vote':
      case 'poll_closed':
        if (roomId == null || payload is! Map) return null;
        final rawMessage = payload['message'] ?? payload;
        if (rawMessage is! Map || _id(rawMessage, 'id', 'id') == null) {
          return null;
        }
        final message = parseChatMessage(Map<String, dynamic>.from(rawMessage));
        return ChatWsMessageEvent(
          roomId: roomId,
          message: message,
          edited: type != 'message' && type != 'message_deleted',
          deleted: type == 'message_deleted' || message.isDeleted,
        );
      case 'reaction':
        if (roomId == null || payload is! Map) return null;
        final messageId = _id(payload, 'message_id', 'messageId');
        if (messageId == null) return null;
        return ChatWsReactionEvent(
          roomId: roomId,
          messageId: messageId,
          reactions: parseReactions(payload['reactions']),
        );
      case 'pins_updated':
        if (roomId == null) return null;
        return ChatWsPinsEvent(
          roomId: roomId,
          pins: parseChatPins(payload ?? map),
        );
      case 'room_created':
      case 'room_updated':
        if (roomId == null) return null;
        ChatRoom? room;
        final roomRaw = payload is Map ? (payload['room'] ?? payload) : null;
        if (roomRaw is Map && _id(roomRaw, 'id', 'id') != null) {
          room = parseChatRoom(Map<String, dynamic>.from(roomRaw));
        }
        return ChatWsRoomEvent(roomId: roomId, room: room);
      case 'room_deleted':
        if (roomId == null) return null;
        return ChatWsRoomEvent(roomId: roomId, deleted: true);
      case 'members_added':
      case 'members_removed':
        if (roomId == null) return null;
        return ChatWsMembersEvent(roomId: roomId);
      case 'e2e_updated':
        return const ChatWsKeysEvent();
      case 'e2e_device':
        return const ChatWsDeviceEvent();
      case 'error':
        return ChatWsError('${map['error'] ?? 'Ошибка чата'}');
      default:
        return null;
    }
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}

int? _id(Map<dynamic, dynamic> payload, String snake, String camel) {
  final value = payload[snake] ?? payload[camel];
  if (value is num && value.isFinite) return value.toInt();
  return int.tryParse('$value');
}
