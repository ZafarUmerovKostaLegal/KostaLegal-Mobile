import 'package:flutter/material.dart';

import '../../../domain/entities/chat_entities.dart';
import '../core/format.dart';

const String kMeId = 'me';

String initialsOf(String name) {
  final parts = name
      .split(RegExp(r'[^0-9A-Za-zА-Яа-яЁё]+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first;
  final second = parts.length > 1 ? parts[1].characters.first : '';
  return (first + second).toUpperCase();
}

@immutable
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.color,
    this.role = '',
    this.email = '',
    this.online = false,
    this.lastSeen = 'был(а) недавно',
  });

  final String id;
  final String name;
  final Color color;
  final String role;
  final String email;
  final bool online;
  final String lastSeen;

  String get firstName => name.split(' ').first;
  String get initials => initialsOf(name);
}

enum ChatType { direct, group, channel, saved }

enum MessageKind { text, image, file, sticker, gif, poll, checklist }

enum MessageStatus { sending, sent, read }

@immutable
class Message {
  const Message({
    required this.id,
    required this.senderId,
    required this.time,
    this.text = '',
    this.kind = MessageKind.text,
    this.status = MessageStatus.read,
    this.replyToId,
    this.fileName,
    this.fileSize,
    this.filePath,
    this.mediaUrl,
    this.poll,
    this.checklist,
    this.edited = false,
    this.deleted = false,
    this.reactions = const {},
    this.myReactions = const {},
    this.attachments = const [],
    this.quote,
    this.source,
  });

  final String id;
  final String senderId;
  final DateTime time;

  final String text;
  final MessageKind kind;
  final MessageStatus status;
  final String? replyToId;
  final String? fileName;
  final String? fileSize;

  final String? filePath;
  final String? mediaUrl;
  final ChatPoll? poll;
  final ChatChecklist? checklist;
  final bool edited;

  final bool deleted;

  final Map<String, int> reactions;
  final Set<String> myReactions;

  final List<ChatAttachment> attachments;

  final Message? quote;

  final ChatMessage? source;

  bool get isMine => senderId == kMeId;

  String get preview {
    switch (kind) {
      case MessageKind.text:
        return deleted ? 'Сообщение удалено' : text;
      case MessageKind.image:
        return text.isEmpty ? 'Фото' : 'Фото · $text';
      case MessageKind.file:
        return fileName ?? 'Файл';
      case MessageKind.sticker:
        return 'Стикер $text';
      case MessageKind.gif:
        return 'GIF';
      case MessageKind.poll:
        return poll?.isQuiz == true ? 'Викторина: $text' : 'Опрос: $text';
      case MessageKind.checklist:
        return 'Чеклист: $text';
    }
  }

  Message copyWith({
    MessageStatus? status,
    Map<String, int>? reactions,
    Set<String>? myReactions,
  }) {
    return Message(
      id: id,
      senderId: senderId,
      time: time,
      text: text,
      kind: kind,
      status: status ?? this.status,
      replyToId: replyToId,
      fileName: fileName,
      fileSize: fileSize,
      filePath: filePath,
      mediaUrl: mediaUrl,
      poll: poll,
      checklist: checklist,
      edited: edited,
      deleted: deleted,
      reactions: reactions ?? this.reactions,
      myReactions: myReactions ?? this.myReactions,
      attachments: attachments,
      quote: quote,
      source: source,
    );
  }
}

@immutable
class Chat {
  const Chat({
    required this.id,
    required this.title,
    required this.type,
    required this.color,
    required this.messages,
    this.peer,
    this.description = '',
    this.avatarPath,
    this.memberIds = const [],
    this.memberCount = 2,
    this.ownerId,
    this.createdAt,
    this.isPublic = false,
    this.membersCanSend = true,
    this.membersCanInvite = true,
    this.signMessages = false,
    this.pinned = false,
    this.muted = false,
    this.unread = 0,
    this.typingName,
    this.postAllowed,
    this.subtitle,
    this.room,
  });

  final String id;
  final String title;
  final ChatType type;
  final Color color;
  final List<Message> messages;

  final AppUser? peer;
  final String description;

  final String? avatarPath;

  final List<String> memberIds;

  final int memberCount;
  final String? ownerId;
  final DateTime? createdAt;

  final bool isPublic;
  final bool membersCanSend;
  final bool membersCanInvite;
  final bool signMessages;

  final bool pinned;
  final bool muted;
  final int unread;

  final String? typingName;

  final bool? postAllowed;

  final String? subtitle;

  final ChatRoom? room;

  Message? get last => messages.isEmpty ? null : messages.last;

  bool get isOnline => type == ChatType.direct && (peer?.online ?? false);

  bool get isOwner => ownerId == kMeId;

  bool get canPost => postAllowed ?? (type != ChatType.channel || isOwner);

  int get members => memberIds.length + 1;

  DateTime get sortTime =>
      last?.time ?? createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  String get statusLine {
    final custom = subtitle;
    if (custom != null) return custom;
    switch (type) {
      case ChatType.direct:
        final presence = (peer?.online ?? false)
            ? 'в сети'
            : (peer?.lastSeen ?? '');
        final role = peer?.role ?? '';
        return role.isEmpty ? presence : '$role · $presence';
      case ChatType.group:
        return plural(members, 'участник', 'участника', 'участников');
      case ChatType.channel:
        return plural(memberCount, 'подписчик', 'подписчика', 'подписчиков');
      case ChatType.saved:
        return 'заметки и файлы для себя';
    }
  }

  Message? messageById(String? id) {
    if (id == null) return null;
    for (final m in messages) {
      if (m.id == id) return m;
    }
    return null;
  }

  Chat copyWith({
    String? title,
    String? description,
    String? avatarPath,
    bool clearAvatar = false,
    List<String>? memberIds,
    bool? isPublic,
    bool? membersCanSend,
    bool? membersCanInvite,
    bool? signMessages,
    List<Message>? messages,
    bool? pinned,
    bool? muted,
    int? unread,
    String? typingName,
    bool clearTyping = false,
  }) {
    return Chat(
      id: id,
      title: title ?? this.title,
      type: type,
      color: color,
      peer: peer,
      description: description ?? this.description,
      avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
      memberIds: memberIds ?? this.memberIds,
      memberCount: memberCount,
      ownerId: ownerId,
      createdAt: createdAt,
      isPublic: isPublic ?? this.isPublic,
      membersCanSend: membersCanSend ?? this.membersCanSend,
      membersCanInvite: membersCanInvite ?? this.membersCanInvite,
      signMessages: signMessages ?? this.signMessages,
      messages: messages ?? this.messages,
      pinned: pinned ?? this.pinned,
      muted: muted ?? this.muted,
      unread: unread ?? this.unread,
      typingName: clearTyping ? null : (typingName ?? this.typingName),
      postAllowed: postAllowed,
      subtitle: subtitle,
      room: room,
    );
  }
}

enum ChatFolder {
  all('Все'),
  unread('Непрочитанные'),
  direct('Личные'),
  groups('Группы'),
  channels('Каналы');

  const ChatFolder(this.label);

  final String label;

  bool matches(Chat chat) {
    switch (this) {
      case ChatFolder.all:
        return true;
      case ChatFolder.unread:
        return chat.unread > 0;
      case ChatFolder.direct:
        return chat.type == ChatType.direct || chat.type == ChatType.saved;
      case ChatFolder.groups:
        return chat.type == ChatType.group;
      case ChatFolder.channels:
        return chat.type == ChatType.channel;
    }
  }
}
