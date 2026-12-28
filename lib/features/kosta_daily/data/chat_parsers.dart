import '../domain/entities/chat_entities.dart';

export '../domain/chat_timeline.dart' show mergeMessagesSorted;

int _num(
  Map<String, dynamic> o,
  String snake,
  String camel, [
  int fallback = 0,
]) {
  final v = o[snake] ?? o[camel];
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? fallback;
}

String? _str(Map<String, dynamic> o, String snake, String camel) {
  final v = o[snake] ?? o[camel];
  return v is String ? v : null;
}

bool _bool(Map<String, dynamic> o, String snake, String camel) {
  final v = o[snake] ?? o[camel];
  return v == true;
}

DateTime? _date(Map<String, dynamic> o, String snake, String camel) {
  final raw = _str(o, snake, camel);
  if (raw == null || raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}

ChatAttachment parseAttachment(Map<String, dynamic> raw) {
  return ChatAttachment(
    id: _num(raw, 'id', 'id'),
    fileName: _str(raw, 'file_name', 'fileName') ?? 'file',
    contentType:
        _str(raw, 'content_type', 'contentType') ?? 'application/octet-stream',
    sizeBytes: _num(raw, 'size_bytes', 'sizeBytes'),
  );
}

ChatReplyTo? parseReplyTo(dynamic raw) {
  if (raw is! Map) return null;
  final o = Map<String, dynamic>.from(raw);
  final messageId = _num(o, 'message_id', 'messageId');
  if (messageId == 0) return null;
  return ChatReplyTo(
    messageId: messageId,
    authorUserId: _num(o, 'author_user_id', 'authorUserId'),
    body: _str(o, 'body', 'body') ?? '',
    isDeleted: _bool(o, 'is_deleted', 'isDeleted'),
    cipher: _filled(o['cipher']),
  );
}

String? _filled(dynamic value) =>
    value is String && value.isNotEmpty ? value : null;

int? _maybeInt(Map<String, dynamic> o, String snake, String camel) {
  final value = o[snake] ?? o[camel];
  return value is num ? value.toInt() : int.tryParse('$value');
}

List<int> _ints(dynamic raw) => [
  if (raw is List)
    for (final value in raw)
      if (value is num) value.toInt() else ?int.tryParse('$value'),
];

List<Map<String, dynamic>> _maps(dynamic raw) => [
  if (raw is List)
    for (final item in raw)
      if (item is Map) Map<String, dynamic>.from(item),
];

ChatPoll? parsePoll(dynamic raw) {
  if (raw is! Map) return null;
  final o = Map<String, dynamic>.from(raw);
  final id = _num(o, 'id', 'id');
  if (id == 0) return null;
  return ChatPoll(
    id: id,
    isQuiz: o['kind'] == 'quiz',
    question: _str(o, 'question', 'question') ?? '',
    options: [
      for (final (i, option) in _maps(o['options']).indexed)
        ChatPollOption(
          index: _num(option, 'index', 'index', i),
          text: _str(option, 'text', 'text') ?? '',
          votes: _num(option, 'votes', 'votes'),
          voterIds: _ints(option['voter_ids'] ?? option['voterIds']),
        ),
    ],
    allowsMultiple: _bool(o, 'allows_multiple', 'allowsMultiple'),
    isAnonymous: _bool(o, 'is_anonymous', 'isAnonymous'),
    isClosed: _bool(o, 'is_closed', 'isClosed'),
    correctOptionIndex: _maybeInt(
      o,
      'correct_option_index',
      'correctOptionIndex',
    ),
    explanation: _filled(o['explanation']),
    totalVoters: _num(o, 'total_voters', 'totalVoters'),
    myVotes: _ints(o['my_votes'] ?? o['myVotes']),
  );
}

ChatChecklist? parseChecklist(dynamic raw) {
  if (raw is! Map) return null;
  final o = Map<String, dynamic>.from(raw);
  final id = _num(o, 'id', 'id');
  if (id == 0) return null;
  return ChatChecklist(
    id: id,
    title: _str(o, 'title', 'title') ?? '',
    tasks: [
      for (final task in _maps(o['tasks']))
        ChatTask(
          id: _num(task, 'id', 'id'),
          text: _str(task, 'text', 'text') ?? '',
          cipher: _filled(task['cipher']),
          completedBy: _maybeInt(
            task,
            'completed_by_user_id',
            'completedByUserId',
          ),
        ),
    ],
    othersCanComplete: _bool(o, 'others_can_complete', 'othersCanComplete'),
    othersCanAppend: _bool(o, 'others_can_append', 'othersCanAppend'),
    canToggle: _bool(o, 'can_toggle', 'canToggle'),
    canAppend: _bool(o, 'can_append', 'canAppend'),
    canRemove: _bool(o, 'can_remove', 'canRemove'),
  );
}

List<ChatReaction> parseReactions(dynamic raw) {
  if (raw is! List) return const [];
  final out = <ChatReaction>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final o = Map<String, dynamic>.from(item);
    final emoji = (_str(o, 'emoji', 'emoji') ?? '').trim();
    if (emoji.isEmpty) continue;
    final userIdsRaw = o['user_ids'] ?? o['userIds'];
    final userIds = userIdsRaw is List
        ? userIdsRaw
              .map((e) => e is num ? e.toInt() : int.tryParse('$e'))
              .whereType<int>()
              .toList()
        : <int>[];
    out.add(
      ChatReaction(
        emoji: emoji,
        count: _num(o, 'count', 'count', userIds.length),
        userIds: userIds,
      ),
    );
  }
  return out;
}

ChatMessage parseChatMessage(Map<String, dynamic> raw) {
  final attachmentsRaw = raw['attachments'];
  final attachments = attachmentsRaw is List
      ? attachmentsRaw
            .whereType<Map>()
            .map((e) => parseAttachment(Map<String, dynamic>.from(e)))
            .toList()
      : <ChatAttachment>[];

  return ChatMessage(
    id: _num(raw, 'id', 'id'),
    roomId: _num(raw, 'room_id', 'roomId'),
    authorUserId: _num(raw, 'author_user_id', 'authorUserId'),
    messageKind: _str(raw, 'message_kind', 'messageKind') ?? 'text',
    body: _str(raw, 'body', 'body') ?? '',
    createdAt: _date(raw, 'created_at', 'createdAt'),
    editedAt: _date(raw, 'edited_at', 'editedAt'),
    isDeleted: _bool(raw, 'is_deleted', 'isDeleted'),
    attachments: attachments,
    replyTo: parseReplyTo(raw['reply_to'] ?? raw['replyTo']),
    reactions: parseReactions(raw['reactions']),
    poll: parsePoll(raw['poll']),
    checklist: parseChecklist(raw['checklist']),
    cipher: _filled(raw['cipher']),
  );
}

ChatRoom parseChatRoom(Map<String, dynamic> raw) {
  final lastRaw = raw['last_message'] ?? raw['lastMessage'];
  ChatMessage? last;
  if (lastRaw is Map) {
    last = parseChatMessage(Map<String, dynamic>.from(lastRaw));
  }

  final hasCanPost = raw.containsKey('can_post') || raw.containsKey('canPost');

  return ChatRoom(
    id: _num(raw, 'id', 'id'),
    slug: _str(raw, 'slug', 'slug'),
    title: _str(raw, 'title', 'title') ?? '',
    roomType: _str(raw, 'room_type', 'roomType') ?? '',
    myRole: _str(raw, 'my_role', 'myRole') ?? '',
    lastMessage: last,
    unreadCount: _num(raw, 'unread_count', 'unreadCount'),
    isCompanyChannel: _bool(raw, 'is_company_channel', 'isCompanyChannel'),
    isChannel: _bool(raw, 'is_channel', 'isChannel'),
    canPost: hasCanPost ? _bool(raw, 'can_post', 'canPost') : true,
    mutedUntil: _date(raw, 'muted_until', 'mutedUntil'),
    encrypted: _bool(raw, 'encrypted', 'encrypted'),
  );
}

ChatPinnedMessage? parsePinnedMessage(dynamic raw) {
  if (raw is! Map) return null;
  final o = Map<String, dynamic>.from(raw);
  final id = _num(o, 'message_id', 'messageId');
  if (id == 0) return null;
  return ChatPinnedMessage(
    messageId: id,
    preview: _str(o, 'preview', 'preview') ?? '',
    messageKind: _str(o, 'message_kind', 'messageKind') ?? 'text',
    authorUserId: _num(o, 'author_user_id', 'authorUserId'),
    pinnedAt: _date(o, 'pinned_at', 'pinnedAt'),
    cipher: _filled(o['cipher']),
  );
}

ChatPins parseChatPins(dynamic raw) {
  final map = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  final itemsRaw = map['items'] is List
      ? map['items'] as List
      : (raw is List ? raw : const []);
  final items = itemsRaw
      .map(parsePinnedMessage)
      .whereType<ChatPinnedMessage>()
      .toList();
  return ChatPins(items: items, canPin: _bool(map, 'can_pin', 'canPin'));
}

List<ChatRoomMember> parseRoomMembers(dynamic raw) {
  final map = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  final items = map['items'] is List ? map['items'] as List : const [];
  final out = <ChatRoomMember>[];
  for (final item in items.whereType<Map>()) {
    final o = Map<String, dynamic>.from(item);
    final userId = _num(o, 'user_id', 'userId');
    if (userId == 0) continue;
    out.add(
      ChatRoomMember(
        userId: userId,
        role: _str(o, 'role', 'role') ?? '',
        joinedAt: _date(o, 'joined_at', 'joinedAt'),
      ),
    );
  }
  return out;
}
