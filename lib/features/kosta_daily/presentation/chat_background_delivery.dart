import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service_platform_interface/flutter_background_service_platform_interface.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class ChatBackgroundDelivery {
  Future<bool> start(int userId);

  Future<void> stop({required bool signedOut});
}

abstract final class ChatBackgroundProtocol {
  static const userIdKey = 'kosta_daily.background.user_id';

  static const foreground = 'foreground';

  static const hello = 'hello';

  static const stop = 'stop';

  static const channelId = 'kosta_chat_service';
  static const notificationId = 7301;
}

class AndroidChatBackgroundDelivery
    with WidgetsBindingObserver
    implements ChatBackgroundDelivery {
  AndroidChatBackgroundDelivery({required this.onStart});

  final void Function(ServiceInstance service) onStart;

  FlutterBackgroundServicePlatform get _service =>
      FlutterBackgroundServicePlatform.instance;
  StreamSubscription<Map<String, dynamic>?>? _hello;
  bool _observing = false;

  bool _configured = false;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get _foreground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  void _sendForeground() {
    if (!_configured) return;
    _service.invoke(ChatBackgroundProtocol.foreground, {'value': _foreground});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _sendForeground();

  @override
  Future<bool> start(int userId) async {
    if (!_isAndroid) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(ChatBackgroundProtocol.userIdKey, userId);
    await _createServiceChannel();
    await _service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: onStart,
        autoStart: true,
        autoStartOnBoot: true,
        isForegroundMode: true,
        notificationChannelId: ChatBackgroundProtocol.channelId,
        foregroundServiceNotificationId: ChatBackgroundProtocol.notificationId,
        initialNotificationTitle: 'Kosta Daily',
        initialNotificationContent: 'Получение новых сообщений',
        foregroundServiceTypes: [AndroidForegroundType.remoteMessaging],
      ),
      iosConfiguration: IosConfiguration(autoStart: false),
    );
    _configured = true;
    if (!_observing) {
      _observing = true;
      WidgetsBinding.instance.addObserver(this);
      _hello = _service
          .on(ChatBackgroundProtocol.hello)
          .listen((_) => _sendForeground());
    }
    if (!await _service.isServiceRunning()) await _service.start();
    _sendForeground();
    return true;
  }

  @override
  Future<void> stop({required bool signedOut}) async {
    if (!_isAndroid || !signedOut) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(ChatBackgroundProtocol.userIdKey);
    try {
      if (await _service.isServiceRunning()) {
        _service.invoke(ChatBackgroundProtocol.stop);
      }
    } on MissingPluginException catch (_) {}
    if (_observing) {
      _observing = false;
      WidgetsBinding.instance.removeObserver(this);
      await _hello?.cancel();
      _hello = null;
    }
  }

  Future<void> _createServiceChannel() async {
    final android = FlutterLocalNotificationsPlugin()
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        ChatBackgroundProtocol.channelId,
        'Подключение к чату',
        description: 'Держит связь с сервером, чтобы сообщения приходили сразу',
        importance: Importance.min,
        showBadge: false,
        playSound: false,
        enableVibration: false,
      ),
    );
  }
}
