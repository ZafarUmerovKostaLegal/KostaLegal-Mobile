import 'dart:async';
import 'dart:typed_data';

import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_entities.dart';
import 'package:kosta_legal/features/kosta_daily/domain/repositories/chat_repository.dart';

ChatMessage chatMessage(int id, {int roomId = 1, int author = 8}) =>
    ChatMessage(
      id: id,
      roomId: roomId,
      authorUserId: author,
      messageKind: 'text',
      body: 'Message $id',
      createdAt: DateTime.utc(2025, 1, 1, 12, id),
    );

class ChatFake implements ChatRepository {
  final events = StreamController<ChatWsInbound>.broadcast();
  final reads = <(int, int?)>[];
  final messageQueries = <(int, int?)>[];
  final posts = <(int, String, int?)>[];
  final uploads = <(int, String, String?, String?, int?)>[];
  Future<ChatMessagesPage>? firstRoomPage;
  Future<ChatMessagesPage>? olderPage;
  bool failSend = false;
  bool failRead = false;
  bool failRooms = false;
  bool failNames = false;
  int connected = 0;
  int disconnected = 0;

  @override
  Stream<ChatWsInbound> get realtime => events.stream;

  @override
  Future<void> connectRealtime() async => connected++;

  @override
  Future<void> disconnectRealtime() async => disconnected++;

  @override
  Future<List<ChatRoom>> getRooms() async {
    if (failRooms) throw ServerException('rooms failed');
    return const [
      ChatRoom(
        id: 1,
        title: 'DM:7:8',
        roomType: 'dm',
        myRole: 'member',
        unreadCount: 2,
        isCompanyChannel: false,
        isChannel: false,
        canPost: true,
      ),
      ChatRoom(
        id: 2,
        title: 'Group',
        roomType: 'group',
        myRole: 'member',
        unreadCount: 0,
        isCompanyChannel: false,
        isChannel: false,
        canPost: true,
      ),
    ];
  }

  @override
  Future<ChatMessagesPage> getMessages(
    int roomId, {
    int? beforeId,
    int limit = 50,
  }) async {
    messageQueries.add((roomId, beforeId));
    if (beforeId != null && olderPage != null) return olderPage!;
    if (roomId == 1 && firstRoomPage != null) return firstRoomPage!;
    return ChatMessagesPage(
      items: [chatMessage(roomId * 10 + 2, roomId: roomId)],
      hasMore: true,
    );
  }

  @override
  Future<ChatMessage> sendMessage(
    int roomId, {
    required String body,
    int? replyToMessageId,
  }) async {
    posts.add((roomId, body, replyToMessageId));
    if (failSend) throw ServerException('send failed');
    return chatMessage(14, roomId: roomId, author: 7);
  }

  @override
  Future<ChatMessage> uploadMessage(
    int roomId, {
    required String filePath,
    String? fileName,
    String? body,
    int? replyToMessageId,
  }) async {
    uploads.add((roomId, filePath, fileName, body, replyToMessageId));
    if (failSend) throw ServerException('send failed');
    return chatMessage(14, roomId: roomId, author: 7);
  }

  @override
  Future<void> markRead(int roomId, {int? messageId}) async {
    reads.add((roomId, messageId));
    if (failRead) throw StateError('receipt failed');
  }

  @override
  Future<Map<int, String>> resolveDisplayNames(List<int> userIds) async {
    if (failNames) throw StateError('names failed');
    return {if (userIds.contains(8)) 8: 'Анна'};
  }

  @override
  Future<Uint8List> getAttachmentFile(int attachmentId) async => Uint8List(0);

  @override
  Future<List<ChatReaction>> toggleReaction(
    int messageId,
    String emoji,
  ) async => [];

  @override
  Future<DateTime?> muteRoom(int roomId, {int? minutes}) async =>
      minutes == null ? null : DateTime.now().add(Duration(minutes: minutes));

  @override
  Future<ChatRoom> createDm(int otherUserId) async => (await getRooms()).first;

  @override
  Future<ChatRoom> createGroup({
    required String title,
    required List<int> memberUserIds,
  }) async => (await getRooms()).last;

  @override
  Future<ChatRoom> createChannel({
    required String title,
    required List<int> memberUserIds,
  }) async => (await getRooms()).last;

  @override
  Future<ChatRoom> patchRoom(int roomId, {required String title}) async {
    final room = (await getRooms()).firstWhere((r) => r.id == roomId);
    return room.copyWith(title: title);
  }

  @override
  Future<void> deleteRoom(int roomId) async {}

  @override
  Future<void> registerPushDevice({
    required String token,
    required String platform,
  }) async {}

  @override
  Future<void> unregisterPushDevice(String token) async {}

  @override
  Future<ChatMessage> patchMessage(
    int roomId,
    int messageId, {
    required String body,
  }) async => chatMessage(messageId).copyWith(body: body);

  @override
  Future<ChatMessage> deleteMessage(int messageId) async =>
      chatMessage(messageId).copyWith(isDeleted: true);

  @override
  Future<ChatPins> getPins(int roomId) async => const ChatPins();

  @override
  Future<ChatPins> pinMessage(int roomId, int messageId) async =>
      const ChatPins();

  @override
  Future<ChatPins> unpinMessage(int roomId, int messageId) async =>
      const ChatPins();

  @override
  Future<List<ChatRoomMember>> getMembers(int roomId) async => members;

  @override
  Future<List<ChatColleague>> getColleagues() async => const [];

  @override
  Future<List<ChatRoomMember>> addMembers(int roomId, List<int> userIds) async {
    calls.add('members:$roomId:$userIds');
    return members = [
      ...members,
      for (final id in userIds) ChatRoomMember(userId: id, role: 'member'),
    ];
  }

  @override
  Future<List<ChatRoomMember>> removeMember(int roomId, int userId) async {
    calls.add('exclude:$roomId:$userId');
    return members = [
      for (final member in members)
        if (member.userId != userId) member,
    ];
  }

  final calls = <String>[];
  ChatMessage? board;
  List<ChatRoomMember> members = const [];

  Future<ChatMessage> _call(String name) async {
    calls.add(name);
    return board ?? (throw ServerException('$name failed'));
  }

  @override
  Future<ChatMessage> createPoll(
    int roomId,
    NewPoll poll, {
    int? replyToMessageId,
  }) => _call('poll:$roomId:${poll.question}:$replyToMessageId');

  @override
  Future<ChatMessage> votePoll(int pollId, int optionIndex) =>
      _call('vote:$pollId:$optionIndex');

  @override
  Future<ChatMessage> closePoll(int pollId) => _call('close:$pollId');

  @override
  Future<ChatMessage> createChecklist(int roomId, NewChecklist checklist) =>
      _call('checklist:$roomId:${checklist.title}');

  @override
  Future<ChatMessage> toggleTask(int checklistId, int taskId) =>
      _call('toggle:$checklistId:$taskId');

  @override
  Future<ChatMessage> addTask(int roomId, int checklistId, String text) =>
      _call('add:$roomId:$checklistId:$text');

  @override
  Future<ChatMessage> removeTask(int checklistId, int taskId) =>
      _call('remove:$checklistId:$taskId');
}
