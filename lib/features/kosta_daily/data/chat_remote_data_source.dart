import 'dart:convert';
import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../domain/entities/chat_entities.dart';
import 'chat_http_transport.dart';
import 'chat_parsers.dart';

abstract class ChatRemoteDataSource {
  Future<List<ChatRoom>> fetchRooms();
  Future<ChatMessagesPage> fetchMessages(
    int roomId, {
    int? beforeId,
    int limit = 50,
  });
  Future<ChatMessage> postMessage(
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
  Future<Map<int, String>> fetchPublicDisplayNames(List<int> userIds);
  Future<List<ChatColleague>> fetchColleagues();
  Future<Uint8List> fetchAttachmentFile(int attachmentId);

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
  Future<void> registerPushDevice({
    required String token,
    required String platform,
  });
  Future<void> unregisterPushDevice(String token);
  Future<ChatMessage> patchMessage(int messageId, {required String body});
  Future<ChatMessage> deleteMessage(int messageId);
  Future<ChatPins> fetchPins(int roomId);
  Future<ChatPins> pinMessage(int roomId, int messageId);
  Future<ChatPins> unpinMessage(int roomId, int messageId);
  Future<List<ChatRoomMember>> fetchMembers(int roomId);
  Future<List<ChatRoomMember>> addMembers(int roomId, List<int> userIds);
  Future<List<ChatRoomMember>> removeMember(int roomId, int userId);

  Future<ChatMessage> createPoll(
    int roomId,
    NewPoll poll, {
    int? replyToMessageId,
    String? cipher,
  });
  Future<ChatMessage> votePoll(int pollId, int optionIndex);
  Future<ChatMessage> closePoll(int pollId);
  Future<ChatMessage> createChecklist(
    int roomId,
    NewChecklist checklist, {
    String? cipher,
  });
  Future<ChatMessage> toggleTask(int checklistId, int taskId);
  Future<ChatMessage> addTask(int checklistId, String text);
  Future<ChatMessage> removeTask(int checklistId, int taskId);
}

class ChatRemoteDataSourceImpl implements ChatRemoteDataSource {
  ChatRemoteDataSourceImpl({required ApiClient apiClient})
    : this.withTransport(ApiClientChatTransport(apiClient));

  ChatRemoteDataSourceImpl.withTransport(this._transport);

  static const _base = '/api/v1/kosta-daily';

  final ChatHttpTransport _transport;

  @override
  Future<List<ChatRoom>> fetchRooms() async {
    final res = await _transport.get('$_base/rooms');
    final raw = jsonDecode(res.body);
    final items = raw is Map && raw['items'] is List
        ? raw['items'] as List
        : (raw is List ? raw : const []);
    return items
        .whereType<Map>()
        .map((e) => parseChatRoom(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<ChatMessagesPage> fetchMessages(
    int roomId, {
    int? beforeId,
    int limit = 50,
  }) async {
    final query = <String, String>{'limit': '${limit.clamp(1, 100)}'};
    if (beforeId != null) query['beforeId'] = '$beforeId';

    final res = await _transport.get(
      '$_base/rooms/$roomId/messages',
      queryParameters: query,
    );
    final raw = jsonDecode(res.body);
    final map = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final itemsRaw = map['items'] is List ? map['items'] as List : const [];
    final items = itemsRaw
        .whereType<Map>()
        .map((e) => parseChatMessage(Map<String, dynamic>.from(e)))
        .toList();
    final hasMore = map['has_more'] == true || map['hasMore'] == true;
    return ChatMessagesPage(items: items, hasMore: hasMore);
  }

  @override
  Future<ChatMessage> postMessage(
    int roomId, {
    required String body,
    int? replyToMessageId,
  }) async {
    final payload = <String, dynamic>{'body': body};
    if (replyToMessageId != null) {
      payload['replyToMessageId'] = replyToMessageId;
    }
    final res = await _transport.post('$_base/rooms/$roomId/messages', payload);
    final raw = jsonDecode(res.body);
    return parseChatMessage(Map<String, dynamic>.from(raw as Map));
  }

  @override
  Future<ChatMessage> uploadMessage(
    int roomId, {
    required String filePath,
    String? fileName,
    String? body,
    int? replyToMessageId,
  }) async {
    final fields = <String, String>{};
    if (body != null && body.trim().isNotEmpty) {
      fields['body'] = body.trim();
    }
    if (replyToMessageId != null) {
      fields['replyToMessageId'] = '$replyToMessageId';
    }
    final res = await _transport.upload(
      '$_base/rooms/$roomId/messages/upload',
      fields: fields,
      filePath: filePath,
      fileName: fileName,
    );
    final raw = jsonDecode(res.body);
    return parseChatMessage(Map<String, dynamic>.from(raw as Map));
  }

  @override
  Future<List<ChatReaction>> toggleReaction(int messageId, String emoji) async {
    final res = await _transport.post('$_base/messages/$messageId/reactions', {
      'emoji': emoji,
    });
    final raw = jsonDecode(res.body);
    if (raw is List) return parseReactions(raw);
    if (raw is Map) {
      final items = raw['items'];
      if (items is List) return parseReactions(items);
      return parseReactions([raw]);
    }
    return const [];
  }

  @override
  Future<void> markRead(int roomId, {int? messageId}) async {
    final payload = <String, dynamic>{};
    if (messageId != null) payload['messageId'] = messageId;
    await _transport.post('$_base/rooms/$roomId/read', payload);
  }

  @override
  Future<Uint8List> fetchAttachmentFile(int attachmentId) =>
      _transport.download('$_base/attachments/$attachmentId/file');

  @override
  Future<DateTime?> muteRoom(int roomId, {int? minutes}) async {
    final res = await _transport.put('$_base/rooms/$roomId/mute', {
      'minutes': minutes,
    });
    final raw = jsonDecode(res.body);
    if (raw is! Map) return null;
    final value = raw['mutedUntil'] ?? raw['muted_until'];
    if (value == null) return null;
    return DateTime.tryParse('$value')?.toLocal();
  }

  @override
  Future<ChatRoom> createDm(int otherUserId) async {
    final res = await _transport.post('$_base/rooms/dm', {
      'otherUserId': otherUserId,
    });
    return parseChatRoom(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
  }

  @override
  Future<ChatRoom> createGroup({
    required String title,
    required List<int> memberUserIds,
  }) async {
    final res = await _transport.post('$_base/rooms', {
      'title': title,
      'memberUserIds': memberUserIds,
    });
    return parseChatRoom(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
  }

  @override
  Future<ChatRoom> createChannel({
    required String title,
    required List<int> memberUserIds,
  }) async {
    final res = await _transport.post('$_base/rooms/channel', {
      'title': title,
      'memberUserIds': memberUserIds,
    });
    return parseChatRoom(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
  }

  @override
  Future<ChatRoom> patchRoom(int roomId, {required String title}) async {
    final res = await _transport.patch('$_base/rooms/$roomId', {
      'title': title,
    });
    return parseChatRoom(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
  }

  @override
  Future<void> deleteRoom(int roomId) async {
    await _transport.delete('$_base/rooms/$roomId');
  }

  @override
  Future<void> registerPushDevice({
    required String token,
    required String platform,
  }) async {
    await _transport.put('$_base/push/device', {
      'token': token,
      'platform': platform,
    });
  }

  @override
  Future<void> unregisterPushDevice(String token) async {
    await _transport.delete('$_base/push/device', body: {'token': token});
  }

  @override
  Future<ChatMessage> patchMessage(
    int messageId, {
    required String body,
  }) async {
    final res = await _transport.patch('$_base/messages/$messageId', {
      'body': body,
    });
    return parseChatMessage(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
  }

  @override
  Future<ChatMessage> deleteMessage(int messageId) async {
    final res = await _transport.delete('$_base/messages/$messageId');
    return parseChatMessage(
      Map<String, dynamic>.from(jsonDecode(res.body) as Map),
    );
  }

  @override
  Future<ChatPins> fetchPins(int roomId) async {
    final res = await _transport.get('$_base/rooms/$roomId/pins');
    return parseChatPins(jsonDecode(res.body));
  }

  @override
  Future<ChatPins> pinMessage(int roomId, int messageId) async {
    final res = await _transport.post('$_base/rooms/$roomId/pins', {
      'messageId': messageId,
    });
    return parseChatPins(jsonDecode(res.body));
  }

  @override
  Future<ChatPins> unpinMessage(int roomId, int messageId) async {
    final res = await _transport.delete('$_base/rooms/$roomId/pins/$messageId');
    return parseChatPins(jsonDecode(res.body));
  }

  @override
  Future<List<ChatRoomMember>> fetchMembers(int roomId) async {
    final res = await _transport.get('$_base/rooms/$roomId/members');
    return parseRoomMembers(jsonDecode(res.body));
  }

  @override
  Future<List<ChatRoomMember>> addMembers(int roomId, List<int> userIds) async {
    final res = await _transport.post('$_base/rooms/$roomId/members', {
      'userIds': userIds,
    });
    return parseRoomMembers(jsonDecode(res.body));
  }

  @override
  Future<List<ChatRoomMember>> removeMember(int roomId, int userId) async {
    final res = await _transport.delete('$_base/rooms/$roomId/members/$userId');
    return parseRoomMembers(jsonDecode(res.body));
  }

  ChatMessage _message(ChatHttpResponse response) => parseChatMessage(
    Map<String, dynamic>.from(jsonDecode(response.body) as Map),
  );

  @override
  Future<ChatMessage> createPoll(
    int roomId,
    NewPoll poll, {
    int? replyToMessageId,
    String? cipher,
  }) async => _message(
    await _transport.post('$_base/rooms/$roomId/polls', {
      'kind': poll.isQuiz ? 'quiz' : 'poll',
      'question': poll.question,
      'options': poll.options,
      'allowsMultiple': poll.allowsMultiple,
      'isAnonymous': poll.isAnonymous,
      'correctOptionIndex': ?poll.correctOptionIndex,
      'explanation': ?poll.explanation,
      'replyToMessageId': ?replyToMessageId,
      'cipher': ?cipher,
    }),
  );

  @override
  Future<ChatMessage> votePoll(int pollId, int optionIndex) async => _message(
    await _transport.post('$_base/polls/$pollId/vote', {
      'optionIndex': optionIndex,
    }),
  );

  @override
  Future<ChatMessage> closePoll(int pollId) async =>
      _message(await _transport.post('$_base/polls/$pollId/close', {}));

  @override
  Future<ChatMessage> createChecklist(
    int roomId,
    NewChecklist checklist, {
    String? cipher,
  }) async => _message(
    await _transport.post('$_base/rooms/$roomId/checklists', {
      'title': checklist.title,
      'tasks': checklist.tasks,
      'othersCanComplete': checklist.othersCanComplete,
      'othersCanAppend': checklist.othersCanAppend,
      'cipher': ?cipher,
    }),
  );

  @override
  Future<ChatMessage> toggleTask(int checklistId, int taskId) async => _message(
    await _transport.post(
      '$_base/checklists/$checklistId/items/$taskId/toggle',
      {},
    ),
  );

  @override
  Future<ChatMessage> addTask(int checklistId, String text) async => _message(
    await _transport.post('$_base/checklists/$checklistId/tasks', {
      'text': text,
    }),
  );

  @override
  Future<ChatMessage> removeTask(int checklistId, int taskId) async => _message(
    await _transport.delete('$_base/checklists/$checklistId/items/$taskId'),
  );

  @override
  Future<Map<int, String>> fetchPublicDisplayNames(List<int> userIds) async {
    final unique = userIds.where((id) => id > 0).toSet().toList();
    if (unique.isEmpty) return {};

    final res = await _transport.get(
      '/api/v1/users/public',
      queryParameters: {'ids': unique.join(','), 'include_archived': 'true'},
      allowErrorStatuses: {400, 503},
    );
    if (res.statusCode >= 400) return {};

    final raw = jsonDecode(res.body);
    final items = raw is Map && raw['items'] is List
        ? raw['items'] as List
        : const [];
    final out = <int, String>{};
    for (final item in items.whereType<Map>()) {
      final o = Map<String, dynamic>.from(item);
      final id = _asInt(o['id']);
      if (id == null) continue;
      final name = (o['display_name'] ?? o['displayName'] ?? o['email'] ?? '')
          .toString()
          .trim();
      if (name.isNotEmpty) out[id] = name;
    }
    return out;
  }

  @override
  Future<List<ChatColleague>> fetchColleagues() async {
    final res = await _transport.get('/api/v1/users/colleagues');
    final raw = jsonDecode(res.body);
    final items = raw is Map && raw['items'] is List
        ? raw['items'] as List
        : (raw is List ? raw : const []);
    final out = <ChatColleague>[];
    for (final item in items.whereType<Map>()) {
      final o = Map<String, dynamic>.from(item);
      final id = _asInt(o['id']);
      if (id == null) continue;
      final email = '${o['email'] ?? ''}'.trim();
      final name = '${o['display_name'] ?? o['displayName'] ?? ''}'.trim();
      final position = '${o['position'] ?? ''}'.trim();
      final role = '${o['role'] ?? ''}'.trim();
      out.add(
        ChatColleague(
          id: id,
          name: name.isNotEmpty ? name : email,
          email: email,
          position: position.isNotEmpty ? position : role,
        ),
      );
    }
    return out;
  }

  int? _asInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse('$v');
  }
}
