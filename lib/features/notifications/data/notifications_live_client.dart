import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:web_socket_channel/web_socket_channel.dart';

import '../domain/app_notification.dart';
import '../domain/notifications_repository.dart';
import 'notification_parsers.dart';

class NotificationsLiveClient implements NotificationsLive {
  NotificationsLiveClient({
    required Future<String?> Function() readAccessToken,
    required Uri Function() gateway,
    WebSocketChannel Function(Uri) openChannel = WebSocketChannel.connect,
  }) : _readAccessToken = readAccessToken,
       _gateway = gateway,
       _openChannel = openChannel;

  final Future<String?> Function() _readAccessToken;
  final Uri Function() _gateway;
  final WebSocketChannel Function(Uri) _openChannel;
  final _received = StreamController<AppNotification>.broadcast();
  final _connected = StreamController<void>.broadcast();
  final _topics = StreamController<String>.broadcast();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _frames;
  Timer? _retry;
  int _epoch = 0;
  int _attempts = 0;
  bool _wanted = false;

  @override
  Stream<AppNotification> get received => _received.stream;

  @override
  Stream<void> get connected => _connected.stream;

  @override
  Stream<String> get topics => _topics.stream;

  @override
  Future<void> connect() async {
    if (_wanted) return;
    _wanted = true;
    await _open(++_epoch);
  }

  @override
  Future<void> disconnect() async {
    _wanted = false;
    _epoch++;
    _attempts = 0;
    await _drop();
  }

  Future<void> dispose() async {
    await disconnect();
    await _received.close();
    await _connected.close();
    await _topics.close();
  }

  Future<void> _open(int epoch) async {
    String? token;
    try {
      token = await _readAccessToken();
    } catch (_) {}
    if (epoch != _epoch) return;
    final value = token?.replaceFirst(RegExp(r'^Bearer\s+'), '') ?? '';
    if (value.isEmpty) {
      _wanted = false;
      return;
    }
    try {
      final base = _gateway();
      final channel = _openChannel(
        base.replace(
          scheme: base.scheme == 'https' ? 'wss' : 'ws',
          path:
              '${base.path.replaceFirst(RegExp(r'/+$'), '')}'
              '/api/v1/notifications/ws',
          queryParameters: {'token': value},
        ),
      );
      _channel = channel;
      _frames = channel.stream.listen(
        _onFrame,
        onError: (Object _) => _lost(epoch),
        onDone: () => _lost(epoch),
        cancelOnError: true,
      );
      await channel.ready;
      if (epoch != _epoch) return;
      _attempts = 0;
      _connected.add(null);
    } catch (_) {
      _lost(epoch);
    }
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

  void _lost(int epoch) {
    if (epoch != _epoch) return;
    final next = ++_epoch;
    unawaited(_drop());
    final seconds = math.min(60, 2 << math.min(_attempts, 5));
    _attempts++;
    _retry = Timer(Duration(seconds: seconds), () => _open(next));
  }

  Future<void> _drop() async {
    _retry?.cancel();
    _retry = null;
    final frames = _frames;
    final channel = _channel;
    _frames = null;
    _channel = null;
    try {
      await frames?.cancel();
      await channel?.sink.close();
    } catch (_) {}
  }
}
