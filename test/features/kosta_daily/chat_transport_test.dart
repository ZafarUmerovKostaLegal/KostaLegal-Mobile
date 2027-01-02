import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_http_transport.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_remote_data_source.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_ws_client.dart';
import 'package:kosta_legal/features/kosta_daily/data/chat_ws_decoder.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  test('decodes nested chat messages and mixed server key styles', () {
    final event =
        decodeChatWsFrame('''
      {"type":"message_edited","roomId":"9","payload":{"message":{
        "id":"42","room_id":9,"authorUserId":7,"body":"Updated",
        "created_at":"2025-01-01T10:00:00Z",
        "attachments":[{"id":2,"file_name":"cover.png"}],
        "replyTo":{"messageId":"41","author_user_id":8},
        "reactions":[{"emoji":"👍","userIds":[7,"8","invalid"]},false]
      }}}
    ''')
            as ChatWsMessageEvent;
    expect(event.roomId, 9);
    expect(event.edited, isTrue);
    expect(event.deleted, isFalse);
    expect(event.message.id, 42);
    expect(event.message.createdAt?.toUtc(), DateTime.utc(2025, 1, 1, 10));
    expect(event.message.replyTo?.messageId, 41);
    expect(event.message.attachments.single.isImage, isTrue);
    expect(event.message.reactions.single.userIds, [7, 8]);
    expect(event.message.reactions.single.count, 2);
  });

  test(
    'ignores malformed and keepalive frames and decodes reaction/deletion',
    () {
      expect(decodeChatWsFrame('{invalid json'), isNull);
      expect(decodeChatWsFrame('{"type":"pong"}'), isNull);
      expect(
        decodeChatWsFrame('{"type":"message","room_id":9,"payload":{}}'),
        isNull,
      );
      expect(
        decodeChatWsFrame('{"type":"reaction","room_id":9,"payload":{}}'),
        isNull,
      );
      final deleted =
          decodeChatWsFrame(
                '{"type":"message_deleted","payload":{"room_id":"9","id":42}}',
              )
              as ChatWsMessageEvent;
      expect(deleted.deleted, isTrue);
      final reaction =
          decodeChatWsFrame(
                '{"type":"reaction","room_id":"9","payload":{"messageId":"42","reactions":[]}}',
              )
              as ChatWsReactionEvent;
      expect(reaction.roomId, 9);
      expect(reaction.messageId, 42);
      expect(reaction.reactions, isEmpty);
    },
  );

  test(
    'socket coalesces connection requests and ignores credentials after logout',
    () async {
      final token = Completer<String?>();
      var reads = 0;
      var opens = 0;
      final client = ChatWsClient.withConnection(
        readAccessToken: () {
          reads++;
          return token.future;
        },
        gateway: () => Uri.parse('https://unused.invalid'),
        openChannel: (_) {
          opens++;
          throw StateError('Socket must not open');
        },
      );
      addTearDown(client.dispose);

      final first = client.connect();
      final second = client.connect();
      await client.disconnect();
      token.complete('Bearer ignored');
      await Future.wait([first, second]);
      expect(reads, 1);
      expect(opens, 0);
    },
  );

  test(
    'socket reconnects after a failed handshake and forwards frames',
    () async {
      final channels = <_OfflineSocket>[];
      final addresses = <Uri>[];
      final reconnected = Completer<void>();
      final client = ChatWsClient.withConnection(
        readAccessToken: () async => 'Bearer test token',
        gateway: () => Uri.parse('https://unused.invalid/gateway/'),
        openChannel: (uri) {
          addresses.add(uri);
          final socket = _OfflineSocket();
          channels.add(socket);
          if (channels.length == 2) reconnected.complete();
          return socket;
        },
      );
      addTearDown(() async {
        await client.dispose();
        for (final socket in channels) {
          await socket.incoming.close();
        }
      });
      await client.connect();
      expect(addresses.single.scheme, 'wss');
      expect(addresses.single.path, '/gateway/api/v1/chat/ws');
      expect(addresses.single.queryParameters, {'token': 'test token'});

      channels.first.handshake.completeError(StateError('handshake failed'));
      await reconnected.future.timeout(const Duration(seconds: 3));
      expect(channels, hasLength(2));
      final connected = client.events.first;
      channels.last.handshake.complete();
      channels.last.incoming.add('{"type":"connected","userId":7}');
      final event = await connected.timeout(const Duration(seconds: 3));
      expect((event as ChatWsConnected).userId, 7);
    },
  );

  testWidgets('socket keeps reconnecting through a long outage', (
    tester,
  ) async {
    var opens = 0;
    final client = ChatWsClient.withConnection(
      readAccessToken: () async => 'token',
      gateway: () => Uri.parse('https://unused.invalid'),
      openChannel: (_) {
        opens++;
        throw StateError('offline');
      },
    );
    await client.connect();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(seconds: 61));
    }
    expect(opens, greaterThan(25));
    await client.disconnect();
    final stopped = opens;
    await tester.pump(const Duration(minutes: 5));
    expect(opens, stopped);
  });

  test('HTTP datasource keeps paging, file and send wire contracts', () async {
    final http = _ChatHttpFake();
    final source = ChatRemoteDataSourceImpl.withTransport(http);
    final page = await source.fetchMessages(4, beforeId: 19, limit: 500);
    expect(page.items.single.id, 18);
    expect(page.hasMore, isTrue);
    expect(http.path, '/api/v1/kosta-daily/rooms/4/messages');
    expect(http.query, {'limit': '100', 'beforeId': '19'});

    expect(
      (await source.postMessage(4, body: 'reply', replyToMessageId: 18)).id,
      19,
    );
    expect(http.payload, {'body': 'reply', 'replyToMessageId': 18});
    expect(
      (await source.uploadMessage(
        4,
        filePath: 'image.png',
        fileName: 'image.png',
        body: '  Caption  ',
        replyToMessageId: 18,
      )).id,
      20,
    );
    expect(http.path, '/api/v1/kosta-daily/rooms/4/messages/upload');
    expect(http.uploaded, ('image.png', 'image.png'));
    expect(http.payload, {'body': 'Caption', 'replyToMessageId': '18'});
    expect(await source.fetchAttachmentFile(31), [0, 1, 255]);
    expect(http.path, '/api/v1/kosta-daily/attachments/31/file');
  });

  test(
    'optional names tolerate expected HTTP errors without decoding them',
    () async {
      final http = _ChatHttpFake();
      final source = ChatRemoteDataSourceImpl.withTransport(http);
      expect(await source.fetchPublicDisplayNames([2, 2, -1, 7]), isEmpty);
      expect(http.path, '/api/v1/users/public');
      expect(http.query, {'ids': '2,7', 'include_archived': 'true'});
      expect(http.allowed, {400, 503});
    },
  );
}

class _OfflineSocket extends Fake implements WebSocketChannel {
  final handshake = Completer<void>();
  final incoming = StreamController<dynamic>.broadcast();

  @override
  Future<void> get ready => handshake.future;

  @override
  Stream<dynamic> get stream => incoming.stream;

  @override
  final WebSocketSink sink = _OfflineSocketSink();
}

class _OfflineSocketSink extends Fake implements WebSocketSink {
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}
}

class _ChatHttpFake implements ChatHttpTransport {
  String? path;
  Map<String, String>? query;
  Set<int>? allowed;
  Map<String, dynamic>? payload;
  (String, String?)? uploaded;

  @override
  Future<ChatHttpResponse> get(
    String path, {
    Map<String, String>? queryParameters,
    Set<int> allowErrorStatuses = const {},
  }) async {
    this.path = path;
    query = queryParameters;
    allowed = allowErrorStatuses;
    if (path == '/api/v1/users/public') {
      return const ChatHttpResponse('Service unavailable', statusCode: 503);
    }
    return const ChatHttpResponse(
      '{"items":[{"id":"18","roomId":4}],"has_more":true}',
      statusCode: 200,
    );
  }

  @override
  Future<ChatHttpResponse> post(String path, Map<String, dynamic> body) async {
    this.path = path;
    payload = body;
    return const ChatHttpResponse('{"id":19}', statusCode: 201);
  }

  @override
  Future<ChatHttpResponse> put(String path, Map<String, dynamic> body) async {
    this.path = path;
    payload = body;
    return const ChatHttpResponse('{"ok":true}', statusCode: 200);
  }

  @override
  Future<ChatHttpResponse> patch(String path, Map<String, dynamic> body) async {
    this.path = path;
    payload = body;
    return const ChatHttpResponse('{"id":19}', statusCode: 200);
  }

  @override
  Future<ChatHttpResponse> delete(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    this.path = path;
    payload = body;
    return const ChatHttpResponse('{"ok":true}', statusCode: 200);
  }

  @override
  Future<ChatHttpResponse> upload(
    String path, {
    required Map<String, String> fields,
    required String filePath,
    String? fileName,
  }) async {
    this.path = path;
    payload = fields;
    uploaded = (filePath, fileName);
    return const ChatHttpResponse('{"id":20}', statusCode: 201);
  }

  @override
  Future<Uint8List> download(String path) async {
    this.path = path;
    return Uint8List.fromList([0, 1, 255]);
  }
}
