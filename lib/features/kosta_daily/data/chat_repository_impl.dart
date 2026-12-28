import 'dart:async';
import 'dart:typed_data';

import '../../../core/error/exceptions.dart';
import '../domain/entities/chat_entities.dart';
import '../domain/repositories/chat_repository.dart';
import 'chat_encryption_repository_impl.dart';
import 'chat_file_types.dart';
import 'chat_remote_data_source.dart';
import 'chat_ws_client.dart';
import 'e2e/e2e_messages.dart';
import 'e2e/e2e_session.dart';

class ChatRepositoryImpl implements ChatRepository {
  ChatRepositoryImpl({
    required ChatRemoteDataSource remote,
    required ChatWsClient ws,
    ChatEncryptionRepositoryImpl? encryption,
  }) : this.withSocket(remote: remote, socket: ws, encryption: encryption);

  ChatRepositoryImpl.withSocket({
    required ChatRemoteDataSource remote,
    required ChatSocket socket,
    ChatEncryptionRepositoryImpl? encryption,
  }) : _remote = remote,
       _ws = socket,
       _encryption = encryption;

  static const maxTextLength = 4000;

  final ChatRemoteDataSource _remote;
  final ChatSocket _ws;
  final ChatEncryptionRepositoryImpl? _encryption;
  StreamSubscription<ChatWsEvent>? _sub;
  StreamSubscription<void>? _keysSub;
  Future<void> _incoming = Future.value();
  final _inbound = StreamController<ChatWsInbound>.broadcast();
  final _attachmentCache = <int, Uint8List>{};
  final _attachmentInflight = <int, Future<Uint8List>>{};

  @override
  Stream<ChatWsInbound> get realtime => _inbound.stream;

  Future<ChatMessage> _open(Future<ChatMessage> message) async =>
      await _encryption?.messages.open(await message) ?? await message;

  Future<ChatRoom> _openRoom(Future<ChatRoom> room) async =>
      await _encryption?.messages.openRoom(await room) ?? await room;

  Future<ChatPins> _openPins(int roomId, Future<ChatPins> pins) async =>
      await _encryption?.messages.openPins(roomId, await pins) ?? await pins;

  Future<ChatMessage> _write(
    int roomId,
    Future<ChatMessage> Function(E2eMessages? seal, ActiveRoomKey? active) send,
  ) {
    final encryption = _encryption;
    if (encryption == null) return send(null, null);
    return _open(
      encryption.session.withRoomKey(
        roomId,
        (active) => send(encryption.messages, active),
      ),
    );
  }

  @override
  Future<List<ChatRoom>> getRooms() async {
    final rooms = await _remote.fetchRooms();
    final encryption = _encryption;
    return encryption == null
        ? rooms
        : Future.wait(rooms.map(encryption.messages.openRoom));
  }

  @override
  Future<ChatMessagesPage> getMessages(
    int roomId, {
    int? beforeId,
    int limit = 50,
  }) async {
    final page = await _remote.fetchMessages(
      roomId,
      beforeId: beforeId,
      limit: limit,
    );
    final encryption = _encryption;
    return encryption == null
        ? page
        : ChatMessagesPage(
            items: await encryption.messages.openAll(page.items),
            hasMore: page.hasMore,
          );
  }

  @override
  Future<ChatMessage> sendMessage(
    int roomId, {
    required String body,
    int? replyToMessageId,
  }) {
    _checkLength(body);
    return _write(
      roomId,
      (seal, active) => _remote.postMessage(
        roomId,
        body: active == null ? body : seal!.sealMessage(active, roomId, body),
        replyToMessageId: replyToMessageId,
      ),
    );
  }

  static void _checkLength(String text) {
    if (text.length > maxTextLength) {
      throw const ServerException('Сообщение длиннее $maxTextLength символов');
    }
  }

  @override
  Future<ChatMessage> uploadMessage(
    int roomId, {
    required String filePath,
    String? fileName,
    String? body,
    int? replyToMessageId,
  }) {
    final caption = body?.trim() ?? '';
    _checkLength(caption);
    return _write(roomId, (seal, active) async {
      if (active == null) {
        return _remote.uploadMessage(
          roomId,
          filePath: filePath,
          fileName: fileName,
          body: body,
          replyToMessageId: replyToMessageId,
        );
      }
      final name = fileName ?? filePath.split(RegExp(r'[/\\]')).last;
      final sealed = await seal!.sealFile(
        active,
        roomId,
        path: filePath,
        name: name,
        type: chatFileType(name),
        caption: caption,
      );
      try {
        return await _remote.uploadMessage(
          roomId,
          filePath: sealed.path,
          fileName: 'encrypted.bin',
          body: sealed.cipher,
          replyToMessageId: replyToMessageId,
        );
      } finally {
        await seal.dropUpload(sealed.path);
      }
    });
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
        final raw = await _remote.fetchAttachmentFile(attachmentId);
        final bytes =
            await _encryption?.messages.openFile(attachmentId, raw) ?? raw;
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
  Future<ChatRoom> createDm(int otherUserId) =>
      _openRoom(_remote.createDm(otherUserId));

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
      _openRoom(_remote.patchRoom(roomId, title: title));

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
  Future<ChatMessage> patchMessage(
    int roomId,
    int messageId, {
    required String body,
  }) {
    _checkLength(body);
    return _write(
      roomId,
      (seal, active) => _remote.patchMessage(
        messageId,
        body: active == null ? body : seal!.sealMessage(active, roomId, body),
      ),
    );
  }

  @override
  Future<ChatMessage> deleteMessage(int messageId) =>
      _open(_remote.deleteMessage(messageId));

  @override
  Future<ChatPins> getPins(int roomId) =>
      _openPins(roomId, _remote.fetchPins(roomId));

  @override
  Future<ChatPins> pinMessage(int roomId, int messageId) =>
      _openPins(roomId, _remote.pinMessage(roomId, messageId));

  @override
  Future<ChatPins> unpinMessage(int roomId, int messageId) =>
      _openPins(roomId, _remote.unpinMessage(roomId, messageId));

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
  Future<ChatMessage> createPoll(
    int roomId,
    NewPoll poll, {
    int? replyToMessageId,
  }) => _write(
    roomId,
    (seal, active) => active == null
        ? _remote.createPoll(roomId, poll, replyToMessageId: replyToMessageId)
        : _remote.createPoll(
            roomId,
            NewPoll(
              isQuiz: poll.isQuiz,
              question: '-',
              options: [for (var i = 1; i <= poll.options.length; i++) '$i'],
              allowsMultiple: poll.allowsMultiple,
              isAnonymous: poll.isAnonymous,
              correctOptionIndex: poll.correctOptionIndex,
            ),
            replyToMessageId: replyToMessageId,
            cipher: seal!.sealPoll(active, roomId, poll),
          ),
  );

  @override
  Future<ChatMessage> votePoll(int pollId, int optionIndex) =>
      _open(_remote.votePoll(pollId, optionIndex));

  @override
  Future<ChatMessage> closePoll(int pollId) => _open(_remote.closePoll(pollId));

  @override
  Future<ChatMessage> createChecklist(int roomId, NewChecklist checklist) =>
      _write(
        roomId,
        (seal, active) => active == null
            ? _remote.createChecklist(roomId, checklist)
            : _remote.createChecklist(
                roomId,
                NewChecklist(
                  title: '-',
                  tasks: [
                    for (final task in checklist.tasks)
                      seal!.sealTask(active, roomId, task),
                  ],
                  othersCanComplete: checklist.othersCanComplete,
                  othersCanAppend: checklist.othersCanAppend,
                ),
                cipher: seal!.sealChecklist(active, roomId, checklist.title),
              ),
      );

  @override
  Future<ChatMessage> toggleTask(int checklistId, int taskId) =>
      _open(_remote.toggleTask(checklistId, taskId));

  @override
  Future<ChatMessage> addTask(int roomId, int checklistId, String text) =>
      _write(
        roomId,
        (seal, active) => _remote.addTask(
          checklistId,
          active == null ? text : seal!.sealTask(active, roomId, text),
        ),
      );

  @override
  Future<ChatMessage> removeTask(int checklistId, int taskId) =>
      _open(_remote.removeTask(checklistId, taskId));

  @override
  Future<void> connectRealtime() async {
    final encryption = _encryption;
    if (encryption != null) {
      encryption.listen();
      _keysSub ??= encryption.changes.listen(
        (_) => _inbound.add(
          const ChatWsInbound(roomId: 0, kind: ChatWsKind.keysChanged),
        ),
      );
    }
    _sub ??= _ws.events.listen(_onEvent);
    await _ws.connect();
  }

  void _onEvent(ChatWsEvent event) {
    if (event is ChatWsMessageEvent) {
      _emit(
        ChatWsInbound(
          roomId: event.roomId,
          kind: ChatWsKind.message,
          message: event.message,
          edited: event.edited,
          deleted: event.deleted,
        ),
      );
    } else if (event is ChatWsReactionEvent) {
      _emit(
        ChatWsInbound(
          roomId: event.roomId,
          kind: ChatWsKind.reaction,
          messageId: event.messageId,
          reactions: event.reactions,
        ),
      );
    } else if (event is ChatWsPinsEvent) {
      _emit(
        ChatWsInbound(
          roomId: event.roomId,
          kind: ChatWsKind.pins,
          pins: event.pins,
        ),
      );
    } else if (event is ChatWsRoomEvent) {
      _emit(
        ChatWsInbound(
          roomId: event.roomId,
          kind: event.deleted ? ChatWsKind.roomDeleted : ChatWsKind.roomUpdated,
          room: event.room,
          deleted: event.deleted,
        ),
      );
    } else if (event is ChatWsMembersEvent) {
      _emit(
        ChatWsInbound(roomId: event.roomId, kind: ChatWsKind.membersChanged),
      );
    }
  }

  void _emit(ChatWsInbound event) {
    final encryption = _encryption;
    if (encryption == null) {
      _inbound.add(event);
      return;
    }
    _incoming = _incoming.then((_) async {
      _inbound.add(await _openInbound(event, encryption.messages));
    });
  }

  Future<ChatWsInbound> _openInbound(
    ChatWsInbound event,
    E2eMessages messages,
  ) async {
    final (:message, :pins, :room) = (
      message: event.message,
      pins: event.pins,
      room: event.room,
    );
    return ChatWsInbound(
      roomId: event.roomId,
      kind: event.kind,
      message: message == null ? null : await messages.open(message),
      messageId: event.messageId,
      reactions: event.reactions,
      pins: pins == null ? null : await messages.openPins(event.roomId, pins),
      room: room == null ? null : await messages.openRoom(room),
      edited: event.edited,
      deleted: event.deleted,
    );
  }

  @override
  Future<void> disconnectRealtime() async {
    final sub = _sub;
    final keysSub = _keysSub;
    _sub = null;
    _keysSub = null;
    await Future.wait([
      ?sub?.cancel(),
      ?keysSub?.cancel(),
      ?_encryption?.stop(),
      _ws.disconnect(),
    ]);
  }
}
