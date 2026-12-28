import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/notifications/data/notification_parsers.dart';
import 'package:kosta_legal/features/notifications/data/notifications_live_client.dart';
import 'package:kosta_legal/features/notifications/data/notifications_repository_impl.dart';
import 'package:kosta_legal/features/notifications/domain/app_notification.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

class _Sink extends Fake implements WebSocketSink {
  @override
  Future<void> close([int? closeCode, String? closeReason]) async {}
}

class _Channel extends Fake implements WebSocketChannel {
  final frames = StreamController<Object?>();

  @override
  Stream<dynamic> get stream => frames.stream;

  @override
  Future<void> get ready async {}

  @override
  WebSocketSink get sink => _Sink();
}

void main() {
  test('rows are read in both spellings and dates are taken as UTC', () {
    final rows = parseNotifications([
      {
        'uuid': 'u1',
        'title': ' Собрание ',
        'description': 'Текст',
        'notification_type': 'todo_board_added',
        'recipient_user_id': 7,
        'created_at': '2026-05-02T09:30:00',
      },
      {
        'uuid': 'u2',
        'title': '',
        'recipientUserId': '8',
        'isArchived': true,
        'createdAt': '2026-05-02T09:30:00Z',
      },
      {'title': 'без идентификатора'},
      null,
    ]);
    expect(rows, hasLength(2));
    expect(rows.first.title, 'Собрание');
    expect(rows.first.recipientId, 7);
    expect(rows.first.createdAt, DateTime.utc(2026, 5, 2, 9, 30).toLocal());
    expect(rows.last.createdAt, rows.first.createdAt);
    expect(rows.last.title, 'Уведомление');
    expect(rows.last.type, 'general');
    expect(rows.last.archived, isTrue);
    expect(parseNotifications({'items': 1}), isEmpty);
  });

  test('the photo path is read', () {
    expect(
      parseNotification({'uuid': 'a', 'photo_path': 'n/a.png'})!.photoPath,
      'n/a.png',
    );
    expect(parseNotification({'uuid': 'a'})!.photoPath, isNull);
  });

  test('requests follow the server contract', () async {
    SharedPreferences.setMockInitialValues({});
    final requests = <http.Request>[];
    final repository = NotificationsRepositoryImpl(
      apiClient: ApiClient(
        sessionTokens: _Tokens(),
        gatewayBase: () => 'https://example.test',
        httpClient: MockClient((request) async {
          requests.add(request);
          final row = {'uuid': 'u1', 'title': 'T', 'description': 'D'};
          return http.Response(
            jsonEncode(request.method == 'GET' ? [row] : row),
            200,
          );
        }),
      ),
      preferences: await SharedPreferences.getInstance(),
    );

    expect((await repository.list()).single.uuid, 'u1');
    await repository.publish(title: ' T ', description: ' D ');
    await repository.archive('u/1');

    expect(requests[0].url.path, '/api/v1/notifications');
    expect(requests[0].url.queryParameters, {'skip': '0', 'limit': '50'});
    expect(jsonDecode(requests[1].body), {'title': 'T', 'description': 'D'});
    expect(requests[2].method, 'POST');
    expect(requests[2].url.path, '/api/v1/notifications/u%2F1/archive');
    expect(jsonDecode(requests[2].body), {'is_archived': true});

    await repository.photo('/api/v1/media/notifications/../a b.png');
    expect(requests[3].url.path, '/api/v1/media/notifications/a%20b.png');

    await repository.saveReadIds(7, {'u1'});
    expect(repository.readIds(7), {'u1'});
    expect(repository.readIds(8), isEmpty);
  });

  test('live frames are decoded and a lost socket is reopened', () async {
    final channels = <_Channel>[];
    final uris = <Uri>[];
    final client = NotificationsLiveClient(
      readAccessToken: () async => 'Bearer abc',
      gateway: () => Uri.parse('https://example.test/base/'),
      openChannel: (uri) {
        uris.add(uri);
        channels.add(_Channel());
        return channels.last;
      },
    );
    final received = <AppNotification>[];
    var connections = 0;
    client.received.listen(received.add);
    final topics = <String>[];
    client.topics.listen(topics.add);
    client.connected.listen((_) => connections++);

    await client.connect();
    await client.connect();
    await pumpEventQueue();
    expect(
      uris.single.toString(),
      'wss://example.test/base/api/v1/notifications/ws?token=abc',
    );
    expect(connections, 1);

    channels.single.frames
      ..add('{"type":"connected"}')
      ..add('not json')
      ..add('{"type":"live","event":"x"}')
      ..add('{"type":"live","event":{"topic":"legal_hub"}}')
      ..add('{"type":"notification","notification":{"uuid":"u1","title":"T"}}');
    await pumpEventQueue();
    expect(received.single.uuid, 'u1');
    expect(topics, ['legal_hub']);

    await channels.single.frames.close();
    await Future<void>.delayed(const Duration(milliseconds: 2200));
    expect(channels, hasLength(2));
    expect(connections, 2);

    await client.disconnect();
    await channels.last.frames.close();
    await Future<void>.delayed(const Duration(milliseconds: 2200));
    expect(channels, hasLength(2));
    await client.dispose();
  });

  test('without a token no socket is opened', () async {
    final client = NotificationsLiveClient(
      readAccessToken: () async => null,
      gateway: () => Uri.parse('https://example.test'),
      openChannel: (_) => fail('must not open'),
    );
    await client.connect();
    await client.dispose();
  });
}
