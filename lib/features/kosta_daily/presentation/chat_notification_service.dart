import 'dart:async';

import 'package:flutter/widgets.dart';

import '../domain/chat_names.dart';
import '../domain/chat_ui_helpers.dart';
import '../domain/entities/chat_entities.dart';
import '../domain/repositories/chat_repository.dart';
import 'chat_background_delivery.dart';
import 'chat_notification_platform.dart';
import 'chat_push_messaging.dart';

typedef ChatNotificationOpenRoom = void Function(int roomId);

abstract interface class ChatNotificationSession {
  Stream<int> get openRoomRequests;
  int? consumePendingRoomId();
  void setSession({required bool onChatPage, int? activeRoomId});
}

class ChatNotificationService implements ChatNotificationSession {
  ChatNotificationService.withPorts({
    required ChatDirectory directory,
    required ChatRealtime realtime,
    required ChatNotificationPlatform platform,
    ChatPushMessaging? push,
    ChatPushDevices? devices,
    ChatBackgroundDelivery? background,
    bool Function()? appInForeground,
    bool Function()? shouldShow,
    bool asksPermission = true,
  }) : _directory = directory,
       _realtime = realtime,
       _platform = platform,
       _push = push,
       _devices = devices,
       _background = background,
       _shouldShow = shouldShow,
       _asksPermission = asksPermission,
       _appInForeground = appInForeground ?? _lifecycleResumed,
       _chatNames = ChatNames(directory);

  ChatNotificationService.background({
    required ChatDirectory directory,
    required ChatRealtime realtime,
    required ChatNotificationPlatform platform,
    required bool Function() shouldShow,
  }) : this.withPorts(
         directory: directory,
         realtime: realtime,
         platform: platform,
         shouldShow: shouldShow,
         asksPermission: false,
       );

  static bool _lifecycleResumed() {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  final ChatDirectory _directory;
  final ChatRealtime _realtime;
  final ChatNotificationPlatform _platform;
  final ChatPushMessaging? _push;
  final ChatPushDevices? _devices;
  final ChatBackgroundDelivery? _background;

  final bool Function()? _shouldShow;
  final bool _asksPermission;
  final bool Function() _appInForeground;
  final ChatNames _chatNames;
  final _openRoomController = StreamController<int>.broadcast();
  final Map<int, ChatRoom> _rooms = {};
  final Map<int, String> _names = {};
  final Map<int, int> _latest = {};

  StreamSubscription<ChatWsInbound>? _sub;
  Future<void>? _starting;
  Future<int?>? _initialization;
  Future<void>? _refreshing;
  int _epoch = 0;
  int? _meId;
  bool _onChatPage = false;
  bool _launchHandled = false;
  int? _activeRoomId;
  int? _pendingRoomId;

  Future<String?>? _pushInit;
  bool _pushLaunchHandled = false;
  StreamSubscription<String>? _tokenSub;

  String? _registeredPush;
  String? _pushToken;
  bool _backgroundActive = false;

  ChatNotificationOpenRoom? onOpenRoom;

  @override
  Stream<int> get openRoomRequests => _openRoomController.stream;

  @override
  int? consumePendingRoomId() {
    final id = _pendingRoomId;
    _pendingRoomId = null;
    return id;
  }

  @override
  void setSession({required bool onChatPage, int? activeRoomId}) {
    _onChatPage = onChatPage;
    _activeRoomId = activeRoomId;
  }

  void requestOpenRoom(int roomId) {
    _pendingRoomId = roomId;
    _openRoomController.add(roomId);
    onOpenRoom?.call(roomId);
  }

  Future<void> start(int meId) {
    if (_meId == meId) {
      if (_starting != null) return _starting!;
      if (_sub != null) return Future.value();
    }
    final epoch = ++_epoch;
    final previous = _resetSubscription();
    _meId = meId;
    return _starting = _start(epoch, previous).whenComplete(() {
      if (_epoch == epoch) _starting = null;
    });
  }

  Future<void> _start(
    int epoch,
    StreamSubscription<ChatWsInbound>? previous,
  ) async {
    await previous?.cancel();
    if (_epoch != epoch) return;

    try {
      final launchRoom = await (_initialization ??= _platform.initialize(
        requestOpenRoom,
      ));
      if (_epoch != epoch) return;
      if (!_launchHandled) {
        _launchHandled = true;
        if (_pendingRoomId == null && launchRoom != null) {
          requestOpenRoom(launchRoom);
        }
      }
    } catch (_) {
      if (_epoch == epoch) _initialization = null;
    }
    if (_epoch != epoch) return;

    if (_asksPermission) {
      try {
        await _platform.requestPermission();
      } catch (_) {}
      if (_epoch != epoch) return;
    }

    unawaited(_startPush(epoch));
    unawaited(_startBackground(epoch, _meId!));

    _sub = _realtime.realtime.listen(
      (event) => unawaited(_onInbound(event, epoch)),
      onError: (Object _) {},
    );
    try {
      await _realtime.connectRealtime();
      if (_epoch == epoch) await _refreshMeta(epoch);
    } catch (_) {
      if (_epoch == epoch) await _resetSubscription()?.cancel();
    }
  }

  Future<void> _startBackground(int epoch, int meId) async {
    final background = _background;
    if (background == null) return;
    try {
      final active = await background.start(meId);
      if (_epoch == epoch) _backgroundActive = active;
    } catch (e) {
      debugPrint('Kosta Daily background delivery failed: $e');
    }
  }

  Future<void> _startPush(int epoch) async {
    final push = _push;
    if (push == null || _devices == null) return;
    try {
      final platform = await (_pushInit ??= push.initialize(requestOpenRoom));
      if (_epoch != epoch || platform == null) return;
      if (!_pushLaunchHandled) {
        _pushLaunchHandled = true;
        final launchRoom = await push.takeLaunchRoomId();
        if (_epoch != epoch) return;
        if (_pendingRoomId == null && launchRoom != null) {
          requestOpenRoom(launchRoom);
        }
      }
      await _tokenSub?.cancel();
      if (_epoch != epoch) return;
      _tokenSub = push.tokenRefreshes.listen(
        (token) => unawaited(_registerPush(token, platform, epoch)),
        onError: (Object _) {},
      );
      final token = await push.token();
      if (token != null) await _registerPush(token, platform, epoch);
    } catch (e) {
      debugPrint('Kosta Daily push registration failed: $e');
      if (_epoch == epoch) _pushInit = null;
    }
  }

  Future<void> _registerPush(String token, String platform, int epoch) async {
    final meId = _meId;
    if (_epoch != epoch || meId == null) return;
    final key = '$meId:$token';
    if (_registeredPush == key) return;
    try {
      await _devices!.registerPushDevice(token: token, platform: platform);
      if (_epoch != epoch) return;
      _registeredPush = key;
      _pushToken = token;
    } catch (e) {
      debugPrint('Kosta Daily push token upload failed: $e');
    }
  }

  Future<void> stop({bool disconnectWs = true, bool signedOut = false}) async {
    final wasStarted = _meId != null;
    _epoch++;
    final tokenSub = _tokenSub;
    _tokenSub = null;
    if (signedOut && wasStarted) {
      _revokePush();
      _backgroundActive = false;
      unawaited(
        _background?.stop(signedOut: true).catchError((Object _) {}) ??
            Future.value(),
      );
    }
    final sub = _resetSubscription();
    _meId = null;
    _starting = null;
    _onChatPage = false;
    _activeRoomId = null;
    _pendingRoomId = null;
    await Future.wait([
      if (sub != null) sub.cancel(),
      if (tokenSub != null) tokenSub.cancel(),
      if (disconnectWs) _realtime.disconnectRealtime(),
    ]);
  }

  void _revokePush() {
    final push = _push;
    final token = _pushToken;
    _pushToken = null;
    _registeredPush = null;
    if (push == null) return;
    unawaited(() async {
      if (token != null) {
        try {
          await _devices?.unregisterPushDevice(token);
        } catch (_) {}
      }
      try {
        await push.deleteToken();
      } catch (_) {}
    }());
  }

  StreamSubscription<ChatWsInbound>? _resetSubscription() {
    final sub = _sub;
    _sub = null;
    _refreshing = null;
    _rooms.clear();
    _names.clear();
    _latest.clear();
    return sub;
  }

  Future<void> _refreshMeta(int epoch) =>
      _refreshing ??= _loadMeta(epoch).whenComplete(() {
        if (_epoch == epoch) _refreshing = null;
      });

  Future<void> _loadMeta(int epoch) async {
    final meId = _meId;
    if (meId == null) return;
    try {
      final rooms = await _directory.getRooms();
      if (_epoch != epoch) return;
      _rooms
        ..clear()
        ..addEntries(rooms.map((r) => MapEntry(r.id, r)));
      for (final room in rooms) {
        _remember(room.id, room.lastMessage?.id ?? 0);
      }
      final names = await _chatNames.lookup(
        meId: meId,
        rooms: rooms,
        known: _names,
      );
      if (_epoch == epoch) _names.addAll(names);
    } catch (_) {}
  }

  void _remember(int roomId, int messageId) {
    if (messageId > (_latest[roomId] ?? 0)) _latest[roomId] = messageId;
  }

  bool _roomIsVisible(int roomId) => _onChatPage && _activeRoomId == roomId;

  Future<void> _onInbound(ChatWsInbound inbound, int epoch) async {
    final meId = _meId;
    final message = inbound.message;
    if (_epoch != epoch || meId == null || message == null) return;
    if (inbound.edited || inbound.deleted || message.isDeleted) return;
    final repeated = message.id <= (_latest[inbound.roomId] ?? 0);
    _remember(inbound.roomId, message.id);
    if (repeated) return;
    if (message.authorUserId == meId || _roomIsVisible(inbound.roomId)) return;
    final shouldShow = _shouldShow;
    if (shouldShow != null) {
      if (!shouldShow()) return;
    } else if ((_registeredPush != null || _backgroundActive) &&
        !_appInForeground()) {
      return;
    }

    if (!_rooms.containsKey(inbound.roomId)) await _refreshMeta(epoch);
    if (_epoch != epoch || _roomIsVisible(inbound.roomId)) return;
    final room = _rooms[inbound.roomId];
    try {
      await _platform.show(
        messageId: message.id,
        roomId: inbound.roomId,
        title: room == null
            ? 'Новое сообщение'
            : resolveRoomTitle(room, meId, _label),
        body: _senderLine(room, message),
      );
    } catch (_) {}
  }

  String _label(int id) => _names[id] ?? 'Пользователь $id';

  String _senderLine(ChatRoom? room, ChatMessage message) {
    final text = message.cipher != null ? '' : messagePreview(message).trim();
    final preview = text.isEmpty ? 'Новое сообщение' : text;
    if (room == null || room.roomType == 'dm') return preview;
    return '${_label(message.authorUserId).split(' ').first}: $preview';
  }
}
