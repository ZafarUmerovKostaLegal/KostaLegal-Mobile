import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/chat_ui_helpers.dart';
import '../../../domain/entities/chat_entities.dart';
import '../../bloc/kosta_daily_bloc.dart';
import '../../bloc/kosta_daily_event.dart';
import '../../bloc/kosta_daily_state.dart';
import '../core/format.dart';
import '../models/models.dart';
import 'settings_cubit.dart';

class ChatsState {
  ChatsState({
    required this.users,
    required this.chats,
    this.activeChatId,
    this.loadingMessages = false,
    this.loadingOlder = false,
    this.hasMore = false,
    this.sending = false,
    this.pins = const ChatPins(),
    this.membersLoaded = false,
    this.colleagues = const [],
  });

  final Map<String, AppUser> users;

  final List<Chat> chats;

  final String? activeChatId;
  final bool loadingMessages;
  final bool loadingOlder;
  final bool hasMore;
  final bool sending;

  final ChatPins pins;
  final bool membersLoaded;

  final List<AppUser> colleagues;

  late final List<Chat> sorted = List<Chat>.of(chats)
    ..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.sortTime.compareTo(a.sortTime);
    });

  late final Map<String, Chat> _byId = {for (final c in chats) c.id: c};

  late final List<AppUser> contacts = colleagues.isNotEmpty
      ? colleagues
      : (users.values.where((u) => u.id != kMeId).toList()
          ..sort((a, b) => a.name.compareTo(b.name)));

  late final int _unreadLoud = chats
      .where((c) => !c.muted)
      .fold(0, (sum, c) => sum + c.unread);
  late final int _unreadAll = chats.fold(0, (sum, c) => sum + c.unread);

  AppUser get me => users[kMeId]!;

  AppUser? user(String id) => users[id];

  int unreadCount({bool includeMuted = false}) =>
      includeMuted ? _unreadAll : _unreadLoud;

  Chat? chatById(String id) => _byId[id];

  Chat? directChatWith(String userId) {
    for (final c in chats) {
      if (c.type == ChatType.direct && c.peer?.id == userId) return c;
    }
    return null;
  }
}

@immutable
class IncomingMessage {
  const IncomingMessage(this.chat, this.message);

  final Chat chat;
  final Message message;
}

const _chatColors = [
  Color(0xFF1F3A5F),
  Color(0xFF2F6F6A),
  Color(0xFF5B4E8C),
  Color(0xFF8A6A3B),
  Color(0xFF3B6A8A),
  Color(0xFF8C4A54),
  Color(0xFF4A5A6E),
];

Color _colorFor(int id) => _chatColors[id.abs() % _chatColors.length];

class ChatsCubit extends Cubit<ChatsState> {
  ChatsCubit({
    required KostaDailyBloc bloc,
    required SettingsCubit settings,
    String myName = '',
  }) : _bloc = bloc,
       _settings = settings,
       _myName = myName,
       super(ChatsState(users: const {}, chats: const [])) {
    _rebuild();
    _blocSub = _bloc.stream.listen((_) => _rebuild());
    _settingsSub = _settings.stream.listen((_) => _rebuild());
  }

  final KostaDailyBloc _bloc;
  final SettingsCubit _settings;
  final String _myName;
  late final StreamSubscription<KostaDailyState> _blocSub;
  late final StreamSubscription<SettingsState> _settingsSub;
  final StreamController<IncomingMessage> _incoming =
      StreamController<IncomingMessage>.broadcast();

  Stream<IncomingMessage> get incoming => _incoming.stream;

  KostaDailyReady? get _ready {
    final s = _bloc.state;
    return s is KostaDailyReady ? s : null;
  }

  String? get activeChatId => _ready?.activeRoomId?.toString();
  Object? _activeOwner;

  void enterChat(String chatId, Object owner) {
    _activeOwner = owner;
    final id = int.tryParse(chatId);
    final ready = _ready;
    if (id == null || ready == null) return;
    if (ready.activeRoomId != id) _bloc.add(KostaDailyRoomOpened(id));
  }

  void leaveChat(Object owner) {
    if (!identical(_activeOwner, owner)) return;
    _activeOwner = null;
    if (_ready?.activeRoomId != null) {
      _bloc.add(const KostaDailyBackToList());
    }
  }

  void refresh() => _bloc.add(const KostaDailyRefreshed());

  String? openDirect(String userId) {
    final existing = state.directChatWith(userId);
    if (existing != null) return existing.id;
    final id = int.tryParse(userId);
    if (id != null) _bloc.add(KostaDailyCreateDm(id));
    return null;
  }

  void createGroup({required String title, required List<String> memberIds}) {
    _bloc.add(
      KostaDailyCreateGroup(
        title: title.trim(),
        memberUserIds: _ids(memberIds),
      ),
    );
  }

  void createChannel({
    required String title,
    List<String> memberIds = const [],
  }) {
    _bloc.add(
      KostaDailyCreateGroup(
        title: title.trim(),
        memberUserIds: _ids(memberIds),
        asChannel: true,
      ),
    );
  }

  void renameChat(String chatId, String title) {
    final value = title.trim();
    final id = int.tryParse(chatId);
    if (value.isEmpty || id == null) return;
    _bloc.add(KostaDailyRenameRoom(roomId: id, title: value));
  }

  void togglePin(String chatId) => _settings.togglePinnedChat(chatId);

  void toggleMute(String chatId) {
    final chat = state.chatById(chatId);
    final id = int.tryParse(chatId);
    if (chat == null || id == null) return;
    _bloc.add(KostaDailyMuteRoom(roomId: id, minutes: chat.muted ? null : 0));
  }

  void markRead(String chatId) {}

  void deleteChat(String chatId) {
    final id = int.tryParse(chatId);
    if (id != null) _bloc.add(KostaDailyDeleteRoom(id));
  }

  void loadMembers() => _bloc.add(const KostaDailyLoadMembers());

  void sendText(String chatId, String text, {String? replyToId}) {
    final body = text.trim();
    if (body.isEmpty || !_isActive(chatId)) return;
    _applyReply(replyToId);
    _bloc.add(KostaDailySendText(body));
  }

  void sendFile(
    String chatId, {
    required String path,
    required String name,
    required int size,
    required bool isImage,
    String? caption,
    String? replyToId,
  }) {
    if (!_isActive(chatId)) return;
    _applyReply(replyToId);
    _bloc.add(
      KostaDailySendFile(filePath: path, fileName: name, caption: caption),
    );
  }

  void sendSticker(String chatId, String sticker) => sendText(chatId, sticker);

  void toggleReaction(String chatId, String messageId, String emoji) {
    final id = int.tryParse(messageId);
    if (id == null || !_isActive(chatId)) return;
    _bloc.add(KostaDailyToggleReaction(messageId: id, emoji: emoji));
  }

  void editMessage(String chatId, String messageId, String text) {
    final id = int.tryParse(messageId);
    final body = text.trim();
    if (id == null || body.isEmpty || !_isActive(chatId)) return;
    _bloc.add(KostaDailyEditMessage(messageId: id, body: body));
  }

  void deleteMessage(String chatId, String messageId) {
    final id = int.tryParse(messageId);
    if (id == null || !_isActive(chatId)) return;
    _bloc.add(KostaDailyDeleteMessage(id));
  }

  void pinMessage(String chatId, String messageId) {
    final id = int.tryParse(messageId);
    if (id == null || !_isActive(chatId)) return;
    _bloc.add(KostaDailyPinMessage(id));
  }

  void unpinMessage(String chatId, String messageId) {
    final id = int.tryParse(messageId);
    if (id == null || !_isActive(chatId)) return;
    _bloc.add(KostaDailyUnpinMessage(id));
  }

  void loadOlder() {
    final s = _ready;
    if (s == null ||
        !s.hasMore ||
        s.loadingOlder ||
        s.loadingMessages ||
        s.messages.isEmpty) {
      return;
    }
    _bloc.add(const KostaDailyLoadOlder());
  }

  bool _isActive(String chatId) => _ready?.activeRoomId?.toString() == chatId;

  List<int> _ids(Iterable<String> ids) => [
    for (final id in ids)
      if (int.tryParse(id) case final v?) v,
  ];

  void _applyReply(String? replyToId) {
    final s = _ready;
    if (s == null) return;
    final target = replyToId == null ? null : int.tryParse(replyToId);
    if (target == null) {
      if (s.replyTo != null) _bloc.add(const KostaDailyReplyCleared());
      return;
    }
    if (s.replyTo?.id == target) return;
    for (final m in s.messages) {
      if (m.id == target) {
        _bloc.add(KostaDailyReplyStarted(m));
        return;
      }
    }
  }

  void _rebuild() {
    if (isClosed) return;
    final s = _ready;
    if (s == null) {
      emit(ChatsState(users: {kMeId: _meUser()}, chats: const []));
      return;
    }
    emit(_map(s, _settings.state.pinnedChats));
  }

  AppUser _meUser() => AppUser(
    id: kMeId,
    name: _settings.state.hasCustomProfileName
        ? _settings.state.profileName
        : (_myName.trim().isEmpty ? 'Мой профиль' : _myName.trim()),
    color: _settings.state.accent,
    role: _settings.state.text(K.profileRole),
    online: true,
    lastSeen: 'в сети',
  );

  String _uid(int userId, int meId) =>
      userId == meId ? kMeId : userId.toString();

  ChatsState _map(KostaDailyReady s, Set<String> pinnedChats) {
    final meId = s.meId;
    final users = <String, AppUser>{kMeId: _meUser()};
    AppUser userFor(int id) {
      final key = _uid(id, meId);
      return users.putIfAbsent(
        key,
        () => AppUser(
          id: key,
          name: s.displayNames[id] ?? 'Коллега',
          color: _colorFor(id),
          lastSeen: 'сотрудник',
        ),
      );
    }

    final colleagues = <AppUser>[];
    for (final c in s.colleagues) {
      if (c.id == meId) continue;
      final user = AppUser(
        id: c.id.toString(),
        name: c.name.isEmpty ? 'Коллега' : c.name,
        color: _colorFor(c.id),
        role: c.position,
        email: c.email,
        lastSeen: c.position.isEmpty ? 'сотрудник' : c.position,
      );
      users[user.id] = user;
      colleagues.add(user);
    }
    colleagues.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );

    for (final id in s.displayNames.keys) {
      if (id != meId) userFor(id);
    }

    Message mapMessage(ChatMessage m) {
      final reply = m.replyTo;
      final attachments = m.isDeleted
          ? const <ChatAttachment>[]
          : m.attachments;
      final first = attachments.isEmpty ? null : attachments.first;
      final body = m.isDeleted ? '' : formatMessagePreview(m.body);
      final reactions = <String, int>{};
      final mine = <String>{};
      for (final r in m.reactions) {
        if (r.count <= 0) continue;
        reactions[r.emoji] = r.count;
        if (r.reactedBy(meId)) mine.add(r.emoji);
      }
      if (m.authorUserId != meId) userFor(m.authorUserId);
      return Message(
        id: m.id.toString(),
        senderId: _uid(m.authorUserId, meId),
        time: m.createdAt?.toLocal() ?? DateTime.now(),
        text: body,
        kind: first == null
            ? MessageKind.text
            : (first.isImage ? MessageKind.image : MessageKind.file),
        status: MessageStatus.sent,
        replyToId: reply?.messageId.toString(),
        fileName: first?.fileName,
        fileSize: first == null ? null : formatBytes(first.sizeBytes),
        edited: m.editedAt != null && !m.isDeleted,
        deleted: m.isDeleted,
        reactions: reactions,
        myReactions: mine,
        attachments: attachments,
        quote: reply == null
            ? null
            : Message(
                id: reply.messageId.toString(),
                senderId: _uid(reply.authorUserId, meId),
                time: DateTime.fromMillisecondsSinceEpoch(0),
                text: reply.isDeleted
                    ? 'Сообщение удалено'
                    : formatMessagePreview(reply.body),
              ),
        source: m,
      );
    }

    final chats = <Chat>[];
    for (final room in s.rooms) {
      final active = room.id == s.activeRoomId;
      final type = room.roomType == 'dm'
          ? ChatType.direct
          : (room.isCompanyChannel ||
                    room.isChannel ||
                    room.roomType == 'channel'
                ? ChatType.channel
                : ChatType.group);
      final otherId = type == ChatType.direct
          ? dmOtherUserId(room, meId)
          : null;
      final peer = otherId == null ? null : userFor(otherId);
      final title = resolveRoomTitle(room, meId, s.labelFor);

      final List<Message> messages;
      if (active) {
        messages = [for (final m in s.messages) mapMessage(m)];
      } else if (room.lastMessage case final last?) {
        messages = [mapMessage(last)];
      } else {
        messages = const [];
      }

      final members = active ? s.members : const <ChatRoomMember>[];
      for (final m in members) {
        if (m.userId != meId) userFor(m.userId);
      }

      String subtitle;
      if (members.isNotEmpty && type != ChatType.direct) {
        subtitle = type == ChatType.channel
            ? plural(members.length, 'подписчик', 'подписчика', 'подписчиков')
            : plural(members.length, 'участник', 'участника', 'участников');
      } else {
        subtitle = roomSubtitle(room);
      }

      final owner = room.myRole == 'owner' || room.myRole == 'admin';
      chats.add(
        Chat(
          id: room.id.toString(),
          title: title,
          type: type,
          color: room.isCompanyChannel
              ? const Color(0xFF1F3A5F)
              : _colorFor(otherId ?? room.id),
          messages: messages,
          peer: peer,
          memberIds: [
            for (final m in members)
              if (m.userId != meId) m.userId.toString(),
          ],
          memberCount: members.length,
          ownerId: owner ? kMeId : null,
          pinned:
              room.isCompanyChannel || pinnedChats.contains(room.id.toString()),
          muted: room.isMuted,
          unread: room.unreadCount,
          postAllowed: room.canPost,
          subtitle: subtitle,
          room: room,
        ),
      );
    }

    return ChatsState(
      users: users,
      chats: chats,
      activeChatId: s.activeRoomId?.toString(),
      loadingMessages: s.loadingMessages,
      loadingOlder: s.loadingOlder,
      hasMore: s.hasMore,
      sending: s.sending,
      pins: s.pins,
      membersLoaded: s.members.isNotEmpty,
      colleagues: colleagues,
    );
  }

  @override
  Future<void> close() async {
    await _blocSub.cancel();
    await _settingsSub.cancel();
    await _incoming.close();
    return super.close();
  }
}
