import 'package:equatable/equatable.dart';

import 'chat_boards.dart';

export 'chat_boards.dart';

class ChatAttachment extends Equatable {
  const ChatAttachment({
    required this.id,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
  });

  final int id;
  final String fileName;
  final String contentType;
  final int sizeBytes;

  bool get isImage {
    if (contentType.toLowerCase().startsWith('image/')) return true;
    final name = fileName.toLowerCase();
    return name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.png') ||
        name.endsWith('.gif') ||
        name.endsWith('.webp') ||
        name.endsWith('.heic') ||
        name.endsWith('.heif');
  }

  @override
  List<Object?> get props => [id, fileName, contentType, sizeBytes];
}

class ChatReplyTo extends Equatable {
  const ChatReplyTo({
    required this.messageId,
    required this.authorUserId,
    required this.body,
    required this.isDeleted,
    this.cipher,
  });

  final int messageId;
  final int authorUserId;
  final String body;
  final bool isDeleted;
  final String? cipher;

  ChatReplyTo copyWith({String? body}) => ChatReplyTo(
    messageId: messageId,
    authorUserId: authorUserId,
    body: body ?? this.body,
    isDeleted: isDeleted,
    cipher: cipher,
  );

  @override
  List<Object?> get props => [messageId, authorUserId, body, isDeleted, cipher];
}

class ChatReaction extends Equatable {
  const ChatReaction({
    required this.emoji,
    required this.count,
    required this.userIds,
  });

  final String emoji;
  final int count;
  final List<int> userIds;

  bool reactedBy(int userId) => userIds.contains(userId);

  @override
  List<Object?> get props => [emoji, count, userIds];
}

class ChatMessage extends Equatable {
  const ChatMessage({
    required this.id,
    required this.roomId,
    required this.authorUserId,
    required this.messageKind,
    required this.body,
    required this.createdAt,
    this.editedAt,
    this.isDeleted = false,
    this.attachments = const [],
    this.replyTo,
    this.reactions = const [],
    this.poll,
    this.checklist,
    this.cipher,
  });

  final int id;
  final int roomId;
  final int authorUserId;
  final String messageKind;
  final String body;
  final DateTime? createdAt;
  final DateTime? editedAt;
  final bool isDeleted;
  final List<ChatAttachment> attachments;
  final ChatReplyTo? replyTo;
  final List<ChatReaction> reactions;
  final ChatPoll? poll;
  final ChatChecklist? checklist;
  final String? cipher;

  ChatMessage copyWith({
    bool? isDeleted,
    List<ChatAttachment>? attachments,
    ChatReplyTo? replyTo,
    List<ChatReaction>? reactions,
    String? body,
    DateTime? editedAt,
    ChatPoll? poll,
    ChatChecklist? checklist,
  }) {
    return ChatMessage(
      id: id,
      roomId: roomId,
      authorUserId: authorUserId,
      messageKind: messageKind,
      body: body ?? this.body,
      createdAt: createdAt,
      editedAt: editedAt ?? this.editedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      attachments: attachments ?? this.attachments,
      replyTo: replyTo ?? this.replyTo,
      reactions: reactions ?? this.reactions,
      poll: poll ?? this.poll,
      checklist: checklist ?? this.checklist,
      cipher: cipher,
    );
  }

  @override
  List<Object?> get props => [
    id,
    roomId,
    authorUserId,
    messageKind,
    body,
    createdAt,
    editedAt,
    isDeleted,
    attachments,
    replyTo,
    reactions,
    poll,
    checklist,
    cipher,
  ];
}

class ChatPinnedMessage extends Equatable {
  const ChatPinnedMessage({
    required this.messageId,
    required this.preview,
    required this.messageKind,
    required this.authorUserId,
    this.pinnedAt,
    this.cipher,
  });

  final int messageId;
  final String preview;
  final String messageKind;
  final int authorUserId;
  final DateTime? pinnedAt;
  final String? cipher;

  ChatPinnedMessage copyWith({String? preview}) => ChatPinnedMessage(
    messageId: messageId,
    preview: preview ?? this.preview,
    messageKind: messageKind,
    authorUserId: authorUserId,
    pinnedAt: pinnedAt,
    cipher: cipher,
  );

  @override
  List<Object?> get props => [
    messageId,
    preview,
    messageKind,
    authorUserId,
    pinnedAt,
    cipher,
  ];
}

class ChatPins extends Equatable {
  const ChatPins({this.items = const [], this.canPin = false});

  final List<ChatPinnedMessage> items;
  final bool canPin;

  @override
  List<Object?> get props => [items, canPin];
}

class ChatRoomMember extends Equatable {
  const ChatRoomMember({
    required this.userId,
    required this.role,
    this.joinedAt,
  });

  final int userId;
  final String role;
  final DateTime? joinedAt;

  @override
  List<Object?> get props => [userId, role, joinedAt];
}

class ChatColleague extends Equatable {
  const ChatColleague({
    required this.id,
    required this.name,
    this.email = '',
    this.position = '',
  });

  final int id;
  final String name;
  final String email;
  final String position;

  @override
  List<Object?> get props => [id, name, email, position];
}

class ChatRoom extends Equatable {
  const ChatRoom({
    required this.id,
    required this.title,
    required this.roomType,
    required this.myRole,
    required this.unreadCount,
    required this.isCompanyChannel,
    required this.isChannel,
    required this.canPost,
    this.slug,
    this.lastMessage,
    this.mutedUntil,
    this.encrypted = false,
  });

  final int id;
  final String? slug;
  final String title;
  final String roomType;
  final String myRole;
  final ChatMessage? lastMessage;
  final int unreadCount;
  final bool isCompanyChannel;
  final bool isChannel;
  final bool canPost;
  final DateTime? mutedUntil;
  final bool encrypted;

  bool get canManageMembers =>
      (roomType == 'group' || roomType == 'channel') && myRole == 'admin';

  bool get canManageGroup => roomType == 'group' && myRole == 'admin';

  bool get canHaveChecklists => roomType == 'group' || roomType == 'dm';

  bool get canBeEncrypted => canHaveChecklists;

  bool get isMuted {
    final until = mutedUntil;
    if (until == null) return false;
    return until.isAfter(DateTime.now());
  }

  ChatRoom copyWith({
    String? title,
    ChatMessage? lastMessage,
    int? unreadCount,
    DateTime? mutedUntil,
    bool clearLastMessage = false,
    bool clearMutedUntil = false,
    bool? encrypted,
  }) {
    return ChatRoom(
      id: id,
      slug: slug,
      title: title ?? this.title,
      roomType: roomType,
      myRole: myRole,
      lastMessage: clearLastMessage ? null : (lastMessage ?? this.lastMessage),
      unreadCount: unreadCount ?? this.unreadCount,
      isCompanyChannel: isCompanyChannel,
      isChannel: isChannel,
      canPost: canPost,
      mutedUntil: clearMutedUntil ? null : (mutedUntil ?? this.mutedUntil),
      encrypted: encrypted ?? this.encrypted,
    );
  }

  @override
  List<Object?> get props => [
    id,
    slug,
    title,
    roomType,
    myRole,
    lastMessage,
    unreadCount,
    isCompanyChannel,
    isChannel,
    canPost,
    mutedUntil,
    encrypted,
  ];
}

class ChatMessagesPage extends Equatable {
  const ChatMessagesPage({required this.items, required this.hasMore});

  final List<ChatMessage> items;
  final bool hasMore;

  @override
  List<Object?> get props => [items, hasMore];
}

const kostaDailyReactionEmojis = <String>[
  '👍',
  '❤️',
  '😂',
  '😮',
  '😢',
  '🔥',
  '👏',
];
