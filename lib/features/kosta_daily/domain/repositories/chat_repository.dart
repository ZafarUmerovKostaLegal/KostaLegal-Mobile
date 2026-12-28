import 'dart:typed_data';

import '../entities/chat_entities.dart';

abstract interface class ChatDirectory {
  Future<List<ChatRoom>> getRooms();
  Future<Map<int, String>> resolveDisplayNames(List<int> userIds);
}

abstract interface class ChatRealtime {
  Stream<ChatWsInbound> get realtime;
  Future<void> connectRealtime();
  Future<void> disconnectRealtime();
}

abstract interface class ChatPushDevices {
  Future<void> registerPushDevice({
    required String token,
    required String platform,
  });
  Future<void> unregisterPushDevice(String token);
}

abstract class ChatRepository
    implements ChatDirectory, ChatRealtime, ChatPushDevices {
  Future<ChatMessagesPage> getMessages(
    int roomId, {
    int? beforeId,
    int limit = 50,
  });
  Future<ChatMessage> sendMessage(
    int roomId, {
    required String body,
    int? replyToMessageId,
  });
  Future<ChatMessage> uploadMessage(
    int roomId, {
    required String filePath,
    String? fileName,
    String? body,
    int? replyToMessageId,
  });
  Future<List<ChatReaction>> toggleReaction(int messageId, String emoji);
  Future<void> markRead(int roomId, {int? messageId});
  Future<Uint8List> getAttachmentFile(int attachmentId);

  Future<DateTime?> muteRoom(int roomId, {int? minutes});
  Future<ChatRoom> createDm(int otherUserId);
  Future<ChatRoom> createGroup({
    required String title,
    required List<int> memberUserIds,
  });
  Future<ChatRoom> createChannel({
    required String title,
    required List<int> memberUserIds,
  });
  Future<ChatRoom> patchRoom(int roomId, {required String title});
  Future<void> deleteRoom(int roomId);
  Future<ChatMessage> patchMessage(
    int roomId,
    int messageId, {
    required String body,
  });
  Future<ChatMessage> deleteMessage(int messageId);
  Future<ChatPins> getPins(int roomId);
  Future<ChatPins> pinMessage(int roomId, int messageId);
  Future<ChatPins> unpinMessage(int roomId, int messageId);
  Future<List<ChatRoomMember>> getMembers(int roomId);

  Future<List<ChatColleague>> getColleagues();
  Future<List<ChatRoomMember>> addMembers(int roomId, List<int> userIds);
  Future<List<ChatRoomMember>> removeMember(int roomId, int userId);

  Future<ChatMessage> createPoll(
    int roomId,
    NewPoll poll, {
    int? replyToMessageId,
  });
  Future<ChatMessage> votePoll(int pollId, int optionIndex);
  Future<ChatMessage> closePoll(int pollId);
  Future<ChatMessage> createChecklist(int roomId, NewChecklist checklist);
  Future<ChatMessage> toggleTask(int checklistId, int taskId);
  Future<ChatMessage> addTask(int roomId, int checklistId, String text);
  Future<ChatMessage> removeTask(int checklistId, int taskId);
}

enum ChatWsKind {
  message,
  reaction,
  pins,
  roomUpdated,
  roomDeleted,
  membersChanged,
  keysChanged,
}

class ChatWsInbound {
  const ChatWsInbound({
    required this.roomId,
    this.kind = ChatWsKind.message,
    this.message,
    this.messageId,
    this.reactions,
    this.pins,
    this.room,
    this.edited = false,
    this.deleted = false,
  });

  final int roomId;
  final ChatWsKind kind;
  final ChatMessage? message;
  final int? messageId;
  final List<ChatReaction>? reactions;
  final ChatPins? pins;
  final ChatRoom? room;
  final bool edited;
  final bool deleted;

  bool get isReactionUpdate => reactions != null && messageId != null;
}
