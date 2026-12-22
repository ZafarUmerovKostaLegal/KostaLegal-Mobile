import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

abstract interface class ChatNotificationPlatform {
  Future<int?> initialize(void Function(int roomId) onOpenRoom);
  Future<void> requestPermission();
  Future<void> show({
    required int messageId,
    required int roomId,
    required String title,
    required String body,
  });
}

class FlutterChatNotificationPlatform implements ChatNotificationPlatform {
  static const _channelId = 'kosta_chat';
  static const _channelName = 'Чат';
  static const _channelDesc = 'Сообщения Kosta Daily';

  final _plugin = FlutterLocalNotificationsPlugin();

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Future<int?> initialize(void Function(int roomId) onOpenRoom) async {
    if (!_isAndroid && !_isIOS) return null;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final roomId = int.tryParse(response.payload ?? '');
        if (roomId != null) onOpenRoom(roomId);
      },
    );
    if (_isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.high,
        ),
      );
    }

    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp != true) return null;
    return int.tryParse(launch?.notificationResponse?.payload ?? '');
  }

  @override
  Future<void> requestPermission() async {
    if (_isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
    } else if (_isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
    }
  }

  @override
  Future<void> show({
    required int messageId,
    required int roomId,
    required String title,
    required String body,
  }) async {
    if (!_isAndroid && !_isIOS) return;
    await _plugin.show(
      id: messageId,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.message,
          styleInformation: BigTextStyleInformation(body),
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: '$roomId',
    );
  }
}
