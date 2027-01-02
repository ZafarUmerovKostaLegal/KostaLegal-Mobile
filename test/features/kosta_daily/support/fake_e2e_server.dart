import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_encryption_repository_impl.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_http_transport.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_remote_data_source.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_repository_impl.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_socket.dart';
import 'package:kosta_legal/features/kosta_daily/data/e2e/e2e_api.dart';
import 'package:kosta_legal/features/kosta_daily/data/e2e/e2e_crypto.dart';
import 'package:kosta_legal/features/kosta_daily/data/e2e/e2e_key_store.dart';
import 'package:kosta_legal/features/kosta_daily/data/e2e/e2e_session.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_entities.dart';

typedef Json = Map<String, dynamic>;

const e2eRoom = 7;

class FakeE2eServer {
  final members = <int>{1, 2};
  String? companyKey;
  final users = <int, Json>{};
  int epoch = 0;
  final keys = <Json>[];
  final messages = <Json>[];
  final files = <int, Uint8List>{};
  final devices = <Json>[];
  Map<int, String>? serverKeys;
  Json Function(int me, String path, Json answer)? intercept;

  Json get _state => {
    'epoch': epoch,
    'stale': keys.any(
      (key) => key['epoch'] == epoch && !members.contains(key['userId']),
    ),
  };

  Never _fail(int status) => throw ServerException('Ошибка $status', status);

  void _accept(String body) {
    final sent = RegExp(r'^e2e1\.(\d+)\.').firstMatch(body)?.group(1);
    final state = _state;
    final fits = state['epoch'] == 0
        ? sent == null
        : state['stale'] != true && sent == '$epoch';
    if (!fits) _fail(409);
  }

  Json handle(int me, String path, [Json body = const {}]) {
    final answer =
        jsonDecode(jsonEncode(_answer(me, path, body))) as Map<String, dynamic>;
    return intercept?.call(me, path, answer) ?? answer;
  }

  Json _answer(int me, String path, Json body) {
    final mine = users[me];
    switch (path) {
      case '/e2e/status':
        return {
          'userId': me,
          'canManage': me == 1,
          'companyKey': companyKey,
          'publicKey': mine?['publicKey'],
          'backup': mine?['backup'],
          if (serverKeys case final kept?) ...{
            'autoKeys': true,
            'serverKey': kept.containsKey(me),
          },
        };
      case '/e2e/company-key':
        companyKey = body['publicKey'] as String;
        return {};
      case '/e2e/me':
        if (mine != null) _fail(409);
        if (companyKey != null && body['escrow'] == null) _fail(400);
        users[me] = {...body};
        return {};
      case '/e2e/me/backup':
        mine!['backup'] = body['backup'];
        return {};
      case '/e2e/users':
        return {
          'userIds': users.keys.toList(),
          'withoutServerKey': [
            if (serverKeys case final kept?)
              for (final id in users.keys)
                if (!kept.containsKey(id)) id,
          ],
        };
      case '/e2e/me/server-key':
        return _keep(me, body);
      case '/e2e/me/server-key/open':
        final secret = serverKeys?[me];
        if (secret == null) _fail(404);
        return {'secret': secret};
      case '/e2e/devices':
        devices.add({'id': devices.length + 1, ...body, 'declined': false});
        return {'id': devices.length};
      case '/e2e/devices/waiting':
        return {
          'request': devices
              .where((d) => d['helperNonce'] == null && d['declined'] != true)
              .lastOrNull,
        };
      case '/e2e/sync':
        final own = [
          if (members.contains(me))
            for (final key in keys)
              if (key['userId'] == me) key,
        ];
        return {
          'keys': [
            for (final key in own)
              {...key, 'senderKey': users[key['senderId']]!['publicKey']},
          ],
          'missing': [
            for (final key in own)
              for (final id in members)
                if (users.containsKey(id) &&
                    !keys.any(
                      (k) => k['epoch'] == key['epoch'] && k['userId'] == id,
                    ))
                  {
                    'roomId': e2eRoom,
                    'epoch': key['epoch'],
                    'userId': id,
                    'publicKey': users[id]!['publicKey'],
                  },
          ],
        };
      case '/e2e/shares':
        for (final item in body['items'] as List) {
          keys.add({...item as Json, 'senderId': me});
        }
        return {};
      case '/e2e/rooms/$e2eRoom':
        return {
          'supported': true,
          ..._state,
          'members': [
            for (final id in members)
              {'userId': id, 'publicKey': users[id]?['publicKey']},
          ],
        };
      case '/e2e/rooms/$e2eRoom/epochs':
        if (body['epoch'] != epoch + 1) _fail(409);
        epoch++;
        for (final item in body['keys'] as List) {
          keys.add({
            ...item as Json,
            'roomId': e2eRoom,
            'epoch': epoch,
            'senderId': me,
          });
        }
        return {};
      case '/rooms/$e2eRoom/messages' when body.isEmpty:
        return {'items': messages};
      case '/rooms/$e2eRoom/messages':
        return _post(me, body['body'] as String, {});
      case '/rooms/$e2eRoom/polls':
        return _post(me, '${body['cipher'] ?? body['question']}', {
          'poll': {
            'id': 1,
            'kind': body['kind'],
            'question': body['question'],
            'options': [
              for (final (i, text) in (body['options'] as List).indexed)
                {'index': i, 'text': text},
            ],
          },
        });
      case '/rooms/$e2eRoom/checklists':
        return _post(me, '${body['cipher'] ?? body['title']}', {
          'checklist': {
            'id': 1,
            'title': body['title'],
            'tasks': [
              for (final (i, text) in (body['tasks'] as List).indexed)
                {'id': i + 1, 'text': 'заглушка', 'cipher': text},
            ],
          },
        });
      case '/rooms/$e2eRoom/pins':
        final pinned = messages.first;
        return {
          'can_pin': true,
          'items': [
            {
              'message_id': pinned['id'],
              'author_user_id': pinned['authorUserId'],
              'preview': pinned['body'],
              'cipher': pinned['cipher'],
            },
          ],
        };
    }
    final kept = RegExp(r'^/e2e/users/(\d+)/server-key$').firstMatch(path);
    if (kept != null) return _keep(int.parse(kept[1]!), body);
    final user = RegExp(r'^/e2e/users/(\d+)/(escrow|backup)$').firstMatch(path);
    if (user != null) {
      final target = users[int.parse(user[1]!)]!;
      if (user[2] == 'backup') target['backup'] = body['backup'];
      return target;
    }
    final device = RegExp(r'^/e2e/devices/(\d+)/?(\w*)$').firstMatch(path);
    if (device != null) return _device(int.parse(device[1]!), device[2]!, body);
    _fail(404);
  }

  Json _keep(int userId, Json body) {
    final kept = serverKeys;
    if (kept == null) _fail(409);
    final secret = body['secret'] as String;
    if (importIdentity(base64Decode(secret)).publicKey !=
        users[userId]?['publicKey']) {
      _fail(400);
    }
    kept[userId] = secret;
    return {'ok': true};
  }

  Json _device(int id, String action, Json body) {
    if (id > devices.length) _fail(404);
    final request = devices[id - 1];
    if (action == 'decline') {
      if (request['sealed'] == null) request['declined'] = true;
    } else if (action.isNotEmpty) {
      final (String? after, Json values) = switch (action) {
        'accept' => (null, {'helperNonce': body['nonce']}),
        'reveal' => (
          'helperNonce',
          {'requestKey': body['requestKey'], 'requestNonce': body['nonce']},
        ),
        _ => ('requestKey', {'sealed': body['sealed']}),
      };
      if (request['declined'] == true ||
          (after != null && request[after] == null) ||
          values.keys.any((key) => request[key] != null)) {
        _fail(409);
      }
      request.addAll(values);
    }
    return request;
  }

  Json _post(int me, String text, Json extra) {
    _accept(text);
    final cipher = text.startsWith('e2e1.') ? text : null;
    final message = {
      'id': messages.length + 1,
      'roomId': e2eRoom,
      'authorUserId': me,
      'body': cipher == null ? text : 'заглушка',
      'cipher': cipher,
      'createdAt': '2026-12-15T10:0${messages.length}:00Z',
      ...extra,
    };
    messages.add(message);
    return message;
  }

  Json upload(int me, String body, String path, String name) {
    final bytes = File(path).readAsBytesSync();
    final message = _post(me, body, {
      'attachments': [
        {
          'id': messages.length + 1,
          'fileName': name,
          'contentType': 'application/octet-stream',
          'sizeBytes': bytes.length,
        },
      ],
    });
    files[message['id'] as int] = bytes;
    return message;
  }

  String get stored => jsonEncode([
    messages,
    keys,
    [for (final user in users.values) user],
    devices,
  ]);
}

class _Transport implements ChatHttpTransport {
  _Transport(this.server, this.me);

  static const _base = '/api/v1/kosta-daily';

  final FakeE2eServer server;
  final int me;

  ChatHttpResponse _ok(Object? value) =>
      ChatHttpResponse(jsonEncode(value), statusCode: 200);

  Future<ChatHttpResponse> _send(String path, [Json body = const {}]) async {
    await Future<void>.delayed(Duration.zero);
    return _ok(server.handle(me, path.replaceFirst(_base, ''), body));
  }

  @override
  Future<ChatHttpResponse> get(
    String path, {
    Map<String, String>? queryParameters,
    Set<int> allowErrorStatuses = const {},
  }) => _send(path);

  @override
  Future<ChatHttpResponse> post(String path, Json body) => _send(path, body);

  @override
  Future<ChatHttpResponse> put(String path, Json body) => _send(path, body);

  @override
  Future<ChatHttpResponse> patch(String path, Json body) => _send(path, body);

  @override
  Future<ChatHttpResponse> delete(String path, {Json? body}) =>
      _send(path, body ?? const {});

  @override
  Future<ChatHttpResponse> upload(
    String path, {
    required Map<String, String> fields,
    required String filePath,
    String? fileName,
  }) async =>
      _ok(server.upload(me, fields['body'] ?? '', filePath, '$fileName'));

  @override
  Future<Uint8List> download(String path) async =>
      server.files[int.parse(path.split('/').reversed.elementAt(1))]!;
}

class MemoryKeyStore implements E2eKeyStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class FakeChatSocket implements ChatSocket {
  final controller = StreamController<ChatWsEvent>.broadcast();

  @override
  Stream<ChatWsEvent> get events => controller.stream;

  @override
  Future<void> connect() async {}

  @override
  Future<void> disconnect() async {}
}

class E2eClient {
  E2eClient(FakeE2eServer server, int me, {MemoryKeyStore? store})
    : store = store ?? MemoryKeyStore() {
    final transport = _Transport(server, me);
    session = E2eSession(api: E2eApi(transport), store: this.store);
    encryption = ChatEncryptionRepositoryImpl(
      session: session,
      socket: socket,
      deviceLabel: 'Приложение, тест',
      pollEvery: const Duration(milliseconds: 5),
      syncDelay: () => Duration.zero,
    );
    chat = ChatRepositoryImpl.withSocket(
      remote: ChatRemoteDataSourceImpl.withTransport(transport),
      socket: socket,
      encryption: encryption,
    );
  }

  final MemoryKeyStore store;
  final socket = FakeChatSocket();
  late final E2eSession session;
  late final ChatEncryptionRepositoryImpl encryption;
  late final ChatRepositoryImpl chat;

  Future<String> register() async {
    await session.handleUpdate();
    final draft = await encryption.draftRecoveryCode();
    await draft.save();
    return draft.code;
  }

  Future<List<ChatMessage>> read() async =>
      (await chat.getMessages(e2eRoom)).items;

  Future<List<String>> bodies() async => [
    for (final message in await read()) message.body,
  ];
}
