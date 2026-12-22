import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/chat_unread.dart';
import '../domain/entities/chat_entities.dart';
import '../domain/repositories/chat_repository.dart';
import 'settings/chat_settings_cubit.dart';

class ChatUnreadController extends ChangeNotifier {
  ChatUnreadController({
    required ChatRepository repository,
    required ChatSettingsCubit settings,
  }) : _repository = repository,
       _settings = settings {
    _settingsSub = _settings.stream.listen((_) {
      _recompute();
      notifyListeners();
    });
  }

  final ChatRepository _repository;
  final ChatSettingsCubit _settings;
  StreamSubscription<ChatSettingsState>? _settingsSub;
  StreamSubscription<ChatWsInbound>? _wsSub;
  List<ChatRoom> _rooms = const [];
  int _total = 0;
  bool _started = false;

  int get total => _total;

  Future<void> start() async {
    if (_started) {
      await refresh();
      return;
    }
    _started = true;
    _wsSub = _repository.realtime.listen((event) {
      if (event.kind == ChatWsKind.message &&
          event.message != null &&
          !event.edited &&
          !event.deleted &&
          !(event.message?.isDeleted ?? false)) {
        final countMuted = _settings.state.countMuted;
        final muted = _rooms
            .where((r) => r.id == event.roomId)
            .any((r) => r.isMuted);
        if (countMuted || !muted) {
          _total += 1;
          notifyListeners();
        }
      }
      if (event.kind == ChatWsKind.roomUpdated ||
          event.kind == ChatWsKind.roomDeleted ||
          event.kind == ChatWsKind.membersChanged) {
        unawaited(refresh());
      }
    });
    try {
      await _repository.connectRealtime();
    } catch (_) {}
    await refresh();
  }

  Future<void> refresh() async {
    try {
      _rooms = await _repository.getRooms();
      _recompute();
      notifyListeners();
    } catch (_) {}
  }

  void applyRooms(List<ChatRoom> rooms) {
    _rooms = rooms;
    _recompute();
    notifyListeners();
  }

  void _recompute() {
    _total = sumChatUnreadTotal(_rooms, countMuted: _settings.state.countMuted);
  }

  @override
  void dispose() {
    unawaited(_settingsSub?.cancel());
    unawaited(_wsSub?.cancel());
    super.dispose();
  }
}
