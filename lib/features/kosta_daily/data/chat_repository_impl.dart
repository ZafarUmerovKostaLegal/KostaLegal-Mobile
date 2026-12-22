import 'dart:async';
import 'dart:typed_data';

import '../domain/entities/chat_entities.dart';
import '../domain/repositories/chat_repository.dart';
import 'chat_remote_data_source.dart';
import 'chat_ws_client.dart';

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl({
    required ChatRemoteDataSource remote,
    required ChatWsClient ws,
  }) : this.withSocket(remote: remote, socket: ws);

  ChatRepositoryImpl.withSocket({
    required ChatRemoteDataSource remote,
    required ChatSocket socket,
  }) : _remote = remote,
       _ws = socket;

  final ChatRemoteDataSource _remote;
  final ChatSocket _ws;
  StreamSubscription<ChatWsEvent>? _sub;
  final _inbound = StreamController<ChatWsInbound>.broadcast();
  final _attachmentCache = <int, Uint8List>{};
  final _attachmentInflight = <int, Future<Uint8List>>{};

  @override
  Stream<ChatWsInbound> get realtime => _inbound.stream;

  @override
  Future<List<ChatRoom>> getRooms() => _remote.fetchRooms();

  @override
  Future<ChatMessagesPage> getMessages(
    int roomId, {
    int? beforeId,
    int limit = 50,
  }) {
    return _remote.fetchMessages(roomId, beforeId: beforeId, limit: limit);
  }

  @override
  Future<ChatMessage> sendMessage(
    int roomId, {
    required String body,
    int? replyToMessageId,
  }) {
    return _remote.postMessage(
      roomId,
      body: body,
      replyToMessageId: replyToMessageId,
    );
  }

  @override
  Future<ChatMessage> uploadMessage(
    int roomId, {
    required String filePath,
    String? fileName,
    String? body,
    int? replyToMessageId,
  }) {
    return _remote.uploadMessage(
      roomId,
      filePath: filePath,
      fileName: fileName,
      body: body,
      replyToMessageId: replyToMessageId,
    );
  }

  @override
  Future<List<ChatReaction>> toggleReaction(int messageId, String emoji) {
    return _remote.toggleReaction(messageId, emoji);
  }

  @override
  Future<void> markRead(int roomId, {int? messageId}) {
    return _remote.markRead(roomId, messageId: messageId);
  }

  @override
  Future<Map<int, String>> resolveDisplayNames(List<int> userIds) {
    return _remote.fetchPublicDisplayNames(userIds);
  }

  @override
  Future<Uint8List> getAttachmentFile(int attachmentId) {
    final cached = _attachmentCache[attachmentId];
    if (cached != null) return Future.value(cached);

    final inflight = _attachmentInflight[attachmentId];
    if (inflight != null) return inflight;

    final future = () async {
      try {
        final bytes = await _remote.fetchAttachmentFile(attachmentId);
        _attachmentCache[attachmentId] = bytes;
        return bytes;
      } finally {
        _attachmentInflight.remove(attachmentId);
      }
    }();
    _attachmentInflight[attachmentId] = future;
    return future;
  }

  @override
  Future<DateTime?> muteRoom(int roomId, {int? minutes}) =>
      _remote.muteRoom(roomId, minutes: minutes);

  @override
  Future<ChatRoom> createDm(int otherUserId) => _remote.createDm(otherUserId);

  @override
  Future<ChatRoom> createGroup({
    required String title,
    required List<int> memberUserIds,
  }) {
    return _remote.createGroup(title: title, memberUserIds: memberUserIds);
  }

  @override
  Future<ChatRoom> createChannel({
    required String title,
    required List<int> memberUserIds,
  }) {
    return _remote.createChannel(title: title, memberUserIds: memberUserIds);
  }

  @override
  Future<ChatRoom> patchRoom(int roomId, {required String title}) =>
      _remote.patchRoom(roomId, title: title);

  @override
  Future<void> deleteRoom(int roomId) => _remote.deleteRoom(roomId);

  @override
  Future<void> registerPushDevice({
    required String token,
    required String platform,
  }) => _remote.registerPushDevice(token: token, platform: platform);

  @override
  Future<void> unregisterPushDevice(String token) =>
      _remote.unregisterPushDevice(token);

  @override
  Future<ChatMessage> patchMessage(int messageId, {required String body}) =>
      _remote.patchMessage(messageId, body: body);

  @override
  Future<ChatMessage> deleteMessage(int messageId) =>
      _remote.deleteMessage(messageId);

  @override
  Future<ChatPins> getPins(int roomId) => _remote.fetchPins(roomId);

  @override
  Future<ChatPins> pinMessage(int roomId, int messageId) =>
      _remote.pinMessage(roomId, messageId);

  @override
  Future<ChatPins> unpinMessage(int roomId, int messageId) =>
      _remote.unpinMessage(roomId, messageId);

  @override
  Future<List<ChatRoomMember>> getMembers(int roomId) =>
      _remote.fetchMembers(roomId);

  @override
  Future<List<ChatColleague>> getColleagues() => _remote.fetchColleagues();

  @override
  Future<List<ChatRoomMember>> addMembers(int roomId, List<int> userIds) =>
      _remote.addMembers(roomId, userIds);

  @override
  Future<List<ChatRoomMember>> removeMember(int roomId, int userId) =>
      _remote.removeMember(roomId, userId);

  @override
  Future<void> connectRealtime() async {
    _sub ??= _ws.events.listen((event) {
      if (event is ChatWsMessageEvent) {
        _inbound.add(
          ChatWsInbound(
            roomId: event.roomId,
            kind: ChatWsKind.message,
            message: event.message,
            edited: event.edited,
            deleted: event.deleted,
          ),
        );
      } else if (event is ChatWsReactionEvent) {
        _inbound.add(
          ChatWsInbound(
            roomId: event.roomId,
            kind: ChatWsKind.reaction,
            messageId: event.messageId,
            reactions: event.reactions,
          ),
        );
      } else if (event is ChatWsPinsEvent) {
        _inbound.add(
          ChatWsInbound(
            roomId: event.roomId,
            kind: ChatWsKind.pins,
            pins: event.pins,
          ),
        );
      } else if (event is ChatWsRoomEvent) {
        _inbound.add(
          ChatWsInbound(
            roomId: event.roomId,
            kind: event.deleted
                ? ChatWsKind.roomDeleted
                : ChatWsKind.roomUpdated,
            room: event.room,
            deleted: event.deleted,
          ),
        );
      } else if (event is ChatWsMembersEvent) {
        _inbound.add(
          ChatWsInbound(roomId: event.roomId, kind: ChatWsKind.membersChanged),
        );
      }
    });
    await _ws.connect();
  }

  @override
  Future<void> disconnectRealtime() async {
    final sub = _sub;
    _sub = null;
    await Future.wait([if (sub != null) sub.cancel(), _ws.disconnect()]);
  }
}
