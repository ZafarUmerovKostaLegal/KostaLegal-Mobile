import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/network/live_socket.dart';
import '../domain/app_notification.dart';
import '../domain/notifications_repository.dart';
import 'notification_parsers.dart';

class NotificationsLiveClient implements NotificationsLive {
  NotificationsLiveClient({
    required Future<String?> Function() readAccessToken,
    required Uri Function() gateway,
    WebSocketChannel Function(Uri) openChannel = WebSocketChannel.connect,
  }) {
    _socket = LiveSocket(
      path: '/api/v1/notifications/ws',
      readAccessToken: readAccessToken,
      gateway: gateway,
      openChannel: openChannel,
      onFrame: _onFrame,
      onConnected: () => _connected.add(null),
    );
  }

  late final LiveSocket _socket;
  final _received = StreamController<AppNotification>.broadcast();
  final _connected = StreamController<void>.broadcast();
  final _topics = StreamController<String>.broadcast();

  @override
  Stream<AppNotification> get received => _received.stream;

  @override
  Stream<void> get connected => _connected.stream;

  @override
  Stream<String> get topics => _topics.stream;

  @override
  Future<void> connect() => _socket.connect();

  @override
  Future<void> disconnect() => _socket.disconnect();

  Future<void> dispose() async {
    await disconnect();
    await _received.close();
    await _connected.close();
    await _topics.close();
  }

  void _onFrame(Object? data) {
    try {
      final frame = jsonDecode('$data');
      if (frame is! Map) return;
      if (frame['type'] == 'live') {
        final event = frame['event'];
        if (event is Map && event['topic'] is String) {
          _topics.add(event['topic'] as String);
        }
        return;
      }
      if (frame['type'] != 'notification') return;
      final item = parseNotification(frame['notification']);
      if (item != null) _received.add(item);
    } on FormatException {
      return;
    }
  }
}
