import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/network/live_socket.dart';
import '../domain/entities/ticket_live_event.dart';
import '../domain/repositories/tickets_live.dart';

class TicketsLiveClient implements TicketsLive {
  TicketsLiveClient({
    required Future<String?> Function() readAccessToken,
    required Uri Function() gateway,
    WebSocketChannel Function(Uri) openChannel = WebSocketChannel.connect,
  }) {
    final socket = LiveSocket(
      path: '/api/v1/tickets/ws/tickets',
      readAccessToken: readAccessToken,
      gateway: gateway,
      openChannel: openChannel,
      onFrame: _onFrame,
      onConnected: _onConnected,
    );
    _events = StreamController<TicketLiveEvent>.broadcast(
      onListen: () => unawaited(socket.connect()),
      onCancel: () {
        _known = false;
        unawaited(socket.disconnect());
      },
    );
  }

  late final StreamController<TicketLiveEvent> _events;
  bool _known = false;

  @override
  Stream<TicketLiveEvent> get events => _events.stream;

  void _onConnected() {
    if (_known) _events.add(const TicketLiveEvent.resync());
    _known = true;
  }

  void _onFrame(Object? data) {
    try {
      final frame = jsonDecode('$data');
      if (frame is! Map || frame['push'] != true) return;
      final kind = '${frame['event'] ?? frame['type'] ?? ''}';
      if (!kind.startsWith('ticket_') && !kind.startsWith('comment_')) return;
      final uuid = frame['ticket_uuid'];
      _events.add(
        uuid is String && uuid.isNotEmpty
            ? TicketLiveEvent(uuid)
            : const TicketLiveEvent.resync(),
      );
    } on FormatException {
      return;
    }
  }
}
