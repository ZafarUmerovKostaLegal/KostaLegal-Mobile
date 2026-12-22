import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/config/api_config.dart';
import '../../../core/network/session_token_access.dart';
import 'chat_socket.dart';
import 'chat_ws_decoder.dart';

export 'chat_socket.dart';

class ChatWsClient implements ChatSocket {
  ChatWsClient({required SessionTokenAccess localDataSource})
    : this.withConnection(
        readAccessToken: localDataSource.readAccessToken,
        gateway: () => Uri.parse(ApiConfig.gatewayBase),
      );

  ChatWsClient.withConnection({
    required Future<String?> Function() readAccessToken,
    required Uri Function() gateway,
    WebSocketChannel Function(Uri) openChannel = WebSocketChannel.connect,
  }) : _readAccessToken = readAccessToken,
       _gateway = gateway,
       _openChannel = openChannel;

  final Future<String?> Function() _readAccessToken;
  final Uri Function() _gateway;
  final WebSocketChannel Function(Uri) _openChannel;
  final _controller = StreamController<ChatWsEvent>.broadcast();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Future<void>? _opening;
  Timer? _ping;
  Timer? _reconnect;
  int _epoch = 0;
  int _attempts = 0;
  bool _disposed = false;
  bool _wanted = false;

  @override
  Stream<ChatWsEvent> get events => _controller.stream;

  @override
  Future<void> connect() {
    if (_disposed) return Future.value();
    _wanted = true;
    if (_channel != null || _reconnect?.isActive == true) return Future.value();
    final pending = _opening;
    if (pending != null) return pending;
    final epoch = _epoch;
    return _opening = _open(epoch).whenComplete(() {
      if (_epoch == epoch) _opening = null;
    });
  }

  @override
  Future<void> disconnect() {
    _wanted = false;
    _epoch++;
    _attempts = 0;
    _opening = null;
    _reconnect?.cancel();
    _reconnect = null;
    return _closeSocket();
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await disconnect();
    await _controller.close();
  }

  bool _isCurrent(int epoch) => !_disposed && _wanted && epoch == _epoch;

  Future<void> _open(int epoch) async {
    try {
      final token = await _readAccessToken();
      if (!_isCurrent(epoch)) return;
      if (token == null || token.isEmpty) {
        _controller.add(const ChatWsError('Нет токена для чата'));
        return;
      }

      final base = _gateway();
      final basePath = base.path.replaceFirst(RegExp(r'/+$'), '');
      final uri = base.replace(
        scheme: base.scheme == 'https' ? 'wss' : 'ws',
        path: '$basePath/api/v1/chat/ws',
        queryParameters: {
          'token': token.replaceFirst(RegExp(r'^Bearer\s+'), ''),
        },
      );
      final channel = _openChannel(uri);
      _channel = channel;
      _sub = channel.stream.listen(
        (data) {
          if (!identical(_channel, channel)) return;
          final event = decodeChatWsFrame(data);
          if (event != null) _controller.add(event);
        },
        onError: (Object _) => _connectionLost(epoch, channel),
        onDone: () => _connectionLost(epoch, channel),
        cancelOnError: true,
      );
      unawaited(_watchHandshake(epoch, channel));
    } catch (_) {
      _connectionLost(epoch, _channel);
    }
  }

  Future<void> _watchHandshake(int epoch, WebSocketChannel channel) async {
    try {
      await channel.ready;
      if (!_isCurrent(epoch) || !identical(_channel, channel)) return;
      _attempts = 0;
      _ping = Timer.periodic(const Duration(seconds: 45), (_) {
        try {
          channel.sink.add(jsonEncode({'type': 'ping'}));
        } catch (_) {
          _connectionLost(epoch, channel);
        }
      });
    } catch (_) {
      _connectionLost(epoch, channel);
    }
  }

  void _connectionLost(int epoch, WebSocketChannel? channel) {
    if (!_isCurrent(epoch) || !identical(_channel, channel)) return;
    unawaited(_closeSocket());
    if (_attempts >= 20 || _reconnect?.isActive == true) return;
    final delayMs = (1000 * (1.5 * _attempts).clamp(1, 30)).round();
    _attempts++;
    _reconnect = Timer(Duration(milliseconds: delayMs), () {
      _reconnect = null;
      unawaited(connect());
    });
  }

  Future<void> _closeSocket() async {
    _ping?.cancel();
    _ping = null;
    final sub = _sub;
    final channel = _channel;
    _sub = null;
    _channel = null;
    try {
      await sub?.cancel();
    } catch (_) {}
    try {
      await channel?.sink.close();
    } catch (_) {}
  }
}
