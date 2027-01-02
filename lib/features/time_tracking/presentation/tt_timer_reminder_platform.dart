import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

abstract interface class TtTimerReminderPlatform {
  Future<void> schedule({
    required DateTime at,
    required String title,
    required String body,
  });

  Future<void> cancel();
}

class FlutterTtTimerReminderPlatform implements TtTimerReminderPlatform {
  static const notificationId = 7302;
  static const _channelId = 'timer_reminder';
  static const _channelName = 'Таймер';
  static const _channelDesc = 'Напоминание о запущенном таймере';

  final _plugin = FlutterLocalNotificationsPlugin();

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> schedule({
    required DateTime at,
    required String title,
    required String body,
  }) async {
    if (!_supported) return;
    await _plugin.zonedSchedule(
      id: notificationId,
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      title: title,
      body: body,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          icon: '@mipmap/ic_launcher',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          styleInformation: BigTextStyleInformation(body),
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
        ),
      ),
    );
  }

  @override
  Future<void> cancel() async {
    if (!_supported) return;
    await _plugin.cancel(id: notificationId);
  }
}
