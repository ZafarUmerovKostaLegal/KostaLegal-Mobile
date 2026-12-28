import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/kosta_daily/domain/entities/chat_entities.dart';
import 'package:kosta_legal/features/kosta_daily/domain/repositories/chat_repository.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_background_delivery.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_notification_platform.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_notification_service.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/chat_push_messaging.dart';

void main() {
  test(
    'notifies only unseen incoming messages and forwards open requests',
    () async {
      final chat = _ChatMetadata();
      final platform = _PlatformFake();
      final service = ChatNotificationService.withPorts(
        directory: chat,
        realtime: chat,
        platform: platform,
      );
      addTearDown(chat.events.close);
      addTearDown(service.stop);
      await service.start(1);
      expect(service.consumePendingRoomId(), 42);
      expect(service.consumePendingRoomId(), isNull);

      service.setSession(onChatPage: true, activeRoomId: 7);
      chat.events.add(_inbound(7));
      chat.events.add(_inbound(8, author: 1));
      chat.events.add(_inbound(8, edited: true));
      chat.events.add(_inbound(8, deleted: true));
      chat.events.add(_inbound(8));
      await Future<void>(() {});
      expect(platform.notifications, [(8, 'Группа', 'Анна: Новость')]);

      final open = service.openRoomRequests.first;
      int? callbackId;
      service.onOpenRoom = (id) => callbackId = id;
      platform.onOpenRoom!(8);
      expect(await open, 8);
      expect(callbackId, 8);
      expect(service.consumePendingRoomId(), 8);
    },
  );

  test(
    'logout invalidates pending notification metadata and updates',
    () async {
      final chat = _ChatMetadata();
      final platform = _PlatformFake();
      final service = ChatNotificationService.withPorts(
        directory: chat,
        realtime: chat,
        platform: platform,
      );
      addTearDown(chat.events.close);
      await service.start(1);

      final metadata = Completer<List<ChatRoom>>();
      chat.pendingRooms = metadata.future;
      chat.events.add(_inbound(9));
      await Future<void>(() {});
      expect(chat.roomLookups, 2);
      await service.stop();
      metadata.complete([]);
      await Future<void>(() {});
      expect(platform.notifications, isEmpty);
      expect(chat.disconnects, 1);
      expect(service.consumePendingRoomId(), isNull);
    },
  );

  test('registers the push token per user and opens the tapped room', () async {
    final chat = _ChatMetadata();
    final push = _PushFake()..launchRoom = 5;
    final devices = _DevicesFake();
    final service = ChatNotificationService.withPorts(
      directory: chat,
      realtime: chat,
      platform: _PlatformFake(launchRoom: null),
      push: push,
      devices: devices,
    );
    addTearDown(chat.events.close);
    addTearDown(push.refreshes.close);

    await service.start(1);
    await pumpEventQueue();
    expect(devices.registered, [('tok-1', 'android')]);
    expect(service.consumePendingRoomId(), 5);

    push.refreshes.add('tok-2');
    push.refreshes.add('tok-2');
    await pumpEventQueue();
    expect(devices.registered.last, ('tok-2', 'android'));
    expect(devices.registered, hasLength(2));

    push.onOpenRoom!(9);
    expect(service.consumePendingRoomId(), 9);

    await service.stop();
    expect(push.deleted, 0);
    push.currentToken = 'tok-2';
    await service.start(1);
    await pumpEventQueue();
    expect(devices.registered, hasLength(2));

    await service.stop(signedOut: true);
    await pumpEventQueue();
    expect(push.deleted, 1);
    expect(devices.unregistered, ['tok-2']);

    await service.start(2);
    await pumpEventQueue();
    expect(devices.registered.last, ('tok-2', 'android'));
    expect(devices.registered, hasLength(3));
    await service.stop();
  });

  test('in background with push, the socket copy is not shown', () async {
    final chat = _ChatMetadata();
    final platform = _PlatformFake(launchRoom: null);
    var foreground = false;
    final service = ChatNotificationService.withPorts(
      directory: chat,
      realtime: chat,
      platform: platform,
      push: _PushFake(),
      devices: _DevicesFake(),
      appInForeground: () => foreground,
    );
    addTearDown(chat.events.close);
    addTearDown(service.stop);
    await service.start(1);
    await pumpEventQueue();

    chat.events.add(_inbound(8));
    await pumpEventQueue();
    expect(platform.notifications, isEmpty);

    foreground = true;
    chat.events.add(_inbound(8));
    await pumpEventQueue();
    expect(platform.notifications, hasLength(1));
  });

  test(
    'without remote push the socket keeps notifying in background',
    () async {
      final chat = _ChatMetadata();
      final platform = _PlatformFake(launchRoom: null);
      final devices = _DevicesFake();
      final service = ChatNotificationService.withPorts(
        directory: chat,
        realtime: chat,
        platform: platform,
        push: _PushFake(platform: null),
        devices: devices,
        appInForeground: () => false,
      );
      addTearDown(chat.events.close);
      addTearDown(service.stop);
      await service.start(1);
      await pumpEventQueue();
      expect(devices.registered, isEmpty);

      chat.events.add(_inbound(8));
      await pumpEventQueue();
      expect(platform.notifications, hasLength(1));
    },
  );

  test('Android service takes over background notifications', () async {
    final chat = _ChatMetadata();
    final platform = _PlatformFake(launchRoom: null);
    final background = _BackgroundFake();
    var foreground = true;
    final service = ChatNotificationService.withPorts(
      directory: chat,
      realtime: chat,
      platform: platform,
      background: background,
      appInForeground: () => foreground,
    );
    addTearDown(chat.events.close);
    await service.start(1);
    await pumpEventQueue();
    expect(background.started, [1]);

    chat.events.add(_inbound(8));
    await pumpEventQueue();
    expect(platform.notifications, hasLength(1));

    foreground = false;
    chat.events.add(_inbound(8));
    await pumpEventQueue();
    expect(platform.notifications, hasLength(1));

    await service.stop();
    expect(background.stops, isEmpty);
    await service.start(1);
    await pumpEventQueue();
    await service.stop(signedOut: true);
    await pumpEventQueue();
    expect(background.stops, [true]);
  });

  test('service isolate notifies only while the app is off screen', () async {
    final chat = _ChatMetadata();
    final platform = _PlatformFake(launchRoom: null);
    var appOnScreen = true;
    final service = ChatNotificationService.background(
      directory: chat,
      realtime: chat,
      platform: platform,
      shouldShow: () => !appOnScreen,
    );
    addTearDown(chat.events.close);
    addTearDown(service.stop);
    await service.start(1);
    await pumpEventQueue();
    expect(platform.permissionRequests, 0);

    chat.events.add(_inbound(8));
    await pumpEventQueue();
    expect(platform.notifications, isEmpty);

    appOnScreen = false;
    chat.events.add(_inbound(8));
    chat.events.add(_inbound(8, author: 1));
    await pumpEventQueue();
    expect(platform.notifications, hasLength(1));
  });

  test('app asks for permission and survives a failed request', () async {
    final chat = _ChatMetadata();
    final platform = _PlatformFake(launchRoom: null)..permissionFails = true;
    final service = ChatNotificationService.withPorts(
      directory: chat,
      realtime: chat,
      platform: platform,
    );
    addTearDown(chat.events.close);
    addTearDown(service.stop);
    await service.start(1);
    expect(platform.permissionRequests, 1);

    chat.events.add(_inbound(8));
    await pumpEventQueue();
    expect(platform.notifications, hasLength(1));
  });
}

var _nextId = 21;

ChatWsInbound _inbound(
  int roomId, {
  int? id,
  int author = 2,
  bool edited = false,
  bool deleted = false,
}) {
  return ChatWsInbound(
    roomId: roomId,
    edited: edited,
    deleted: deleted,
    message: ChatMessage(
      id: id ?? _nextId++,
      roomId: roomId,
      authorUserId: author,
      messageKind: 'text',
      body: 'Новость',
      createdAt: null,
    ),
  );
}

class _ChatMetadata implements ChatRealtime, ChatDirectory {
  final events = StreamController<ChatWsInbound>.broadcast();
  Future<List<ChatRoom>>? pendingRooms;
  int roomLookups = 0;
  int disconnects = 0;

  @override
  Stream<ChatWsInbound> get realtime => events.stream;

  @override
  Future<void> connectRealtime() async {}

  @override
  Future<void> disconnectRealtime() async => disconnects++;

  @override
  Future<List<ChatRoom>> getRooms() async {
    roomLookups++;
    if (pendingRooms != null) return pendingRooms!;
    return [
      ChatRoom(
        id: 8,
        title: 'Группа',
        roomType: 'group',
        myRole: 'member',
        unreadCount: 0,
        isCompanyChannel: false,
        isChannel: false,
        canPost: true,
        lastMessage: _inbound(8, id: 20).message,
      ),
    ];
  }

  @override
  Future<Map<int, String>> resolveDisplayNames(List<int> userIds) async => {
    2: 'Анна Петрова',
  };
}

class _PlatformFake implements ChatNotificationPlatform {
  _PlatformFake({this.launchRoom = 42});

  final int? launchRoom;
  void Function(int)? onOpenRoom;
  final notifications = <(int, String, String)>[];
  int permissionRequests = 0;
  bool permissionFails = false;

  @override
  Future<int?> initialize(void Function(int) onOpenRoom) async {
    this.onOpenRoom = onOpenRoom;
    return launchRoom;
  }

  @override
  Future<void> requestPermission() async {
    permissionRequests++;
    if (permissionFails) throw StateError('no activity');
  }

  @override
  Future<void> show({
    required int messageId,
    required int roomId,
    required String title,
    required String body,
  }) async {
    notifications.add((roomId, title, body));
  }
}

class _PushFake implements ChatPushMessaging {
  _PushFake({this.platform = 'android'});

  final String? platform;
  final refreshes = StreamController<String>.broadcast();
  void Function(int)? onOpenRoom;
  int? launchRoom;
  String currentToken = 'tok-1';
  int deleted = 0;

  @override
  Future<String?> initialize(void Function(int) onOpenRoom) async {
    this.onOpenRoom = onOpenRoom;
    return platform;
  }

  @override
  Future<int?> takeLaunchRoomId() async => launchRoom;

  @override
  Future<String?> token() async => currentToken;

  @override
  Stream<String> get tokenRefreshes => refreshes.stream;

  @override
  Future<void> deleteToken() async => deleted++;
}

class _DevicesFake implements ChatPushDevices {
  final registered = <(String, String)>[];
  final unregistered = <String>[];

  @override
  Future<void> registerPushDevice({
    required String token,
    required String platform,
  }) async => registered.add((token, platform));

  @override
  Future<void> unregisterPushDevice(String token) async =>
      unregistered.add(token);
}

class _BackgroundFake implements ChatBackgroundDelivery {
  final started = <int>[];
  final stops = <bool>[];

  @override
  Future<bool> start(int userId) async {
    started.add(userId);
    return true;
  }

  @override
  Future<void> stop({required bool signedOut}) async => stops.add(signedOut);
}
