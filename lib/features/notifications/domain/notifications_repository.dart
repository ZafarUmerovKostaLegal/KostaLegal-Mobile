import 'app_notification.dart';

abstract interface class NotificationsRepository {
  Future<List<AppNotification>> list();

  Future<AppNotification> publish({
    required String title,
    required String description,
  });

  Future<void> archive(String uuid);

  Set<String> readIds(int userId);

  Future<void> saveReadIds(int userId, Set<String> ids);
}

abstract interface class NotificationsLive {
  Stream<AppNotification> get received;

  Stream<void> get connected;

  Stream<String> get topics;

  Future<void> connect();

  Future<void> disconnect();
}
