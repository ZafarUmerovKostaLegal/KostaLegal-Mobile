import 'dart:async';
import 'dart:math' as math;

import 'package:web_socket_channel/web_socket_channel.dart';

class LiveSocket {
  LiveSocket({
    required this.path,
    required this.readAccessToken,
    required this.gateway,
    required this.onFrame,
    required this.onConnected,
    this.openChannel = WebSocketChannel.connect,
  });

  final String path;
  final Future<String?> Function() readAccessToken;
  final Uri Function() gateway;
  final void Function(Object? data) onFrame;
  final void Function() onConnected;
  final WebSocketChannel Function(Uri) openChannel;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _frames;
  Timer? _retry;
  int _epoch = 0;
  int _attempts = 0;
  bool _wanted = false;

  Future<void> connect() async {
    if (_wanted) return;
    _wanted = true;
    await _open(++_epoch);
  }

  Future<void> disconnect() async {
    _wanted = false;
    _epoch++;
    _attempts = 0;
    await _drop();
  }

  Future<void> _open(int epoch) async {
    String? token;
    try {
      token = await readAccessToken();
    } catch (_) {}
    if (epoch != _epoch) return;
    final value = token?.replaceFirst(RegExp(r'^Bearer\s+'), '') ?? '';
    if (value.isEmpty) {
      _wanted = false;
      return;
    }
    try {
      final base = gateway();
      final channel = openChannel(
        base.replace(
          scheme: base.scheme == 'https' ? 'wss' : 'ws',
          path: '${base.path.replaceFirst(RegExp(r'/+$'), '')}$path',
          queryParameters: {'token': value},
        ),
      );
      _channel = channel;
      _frames = channel.stream.listen(
        onFrame,
        onError: (Object _) => _lost(epoch),
        onDone: () => _lost(epoch),
        cancelOnError: true,
      );
      await channel.ready;
      if (epoch != _epoch) return;
      _attempts = 0;
      onConnected();
    } catch (_) {
      _lost(epoch);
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
