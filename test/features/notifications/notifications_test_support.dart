import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/notifications/domain/app_notification.dart';
import 'package:kosta_legal/features/notifications/domain/notifications_repository.dart';

const employee = User(
  id: 7,
  email: 'user@example.test',
  displayName: 'Сотрудник',
  role: 'Сотрудник',
);
const partner = User(
  id: 9,
  email: 'partner@example.test',
  displayName: 'Партнёр',
  role: 'Партнер',
);

final announcement = AppNotification(
  uuid: 'a',
  title: 'Собрание',
  description: 'Завтра в 10:00',
  createdAt: DateTime(2026, 5, 2, 9),
);
final personalTicket = AppNotification(
  uuid: 'b',
  title: 'Заявка согласована',
  description: 'Принтер (ticket:11111111-2222-3333-4444-555555555555)',
  type: 'ticket_approved',
  recipientId: 9,
  createdAt: DateTime(2026, 5, 3, 9),
);

class FakeNotificationsRepository implements NotificationsRepository {
  List<AppNotification> items = [announcement, personalTicket];
  Object? failure;
  Object? archiveFailure;
  final saved = <int, Set<String>>{};
  final archived = <String>[];
  final published = <(String, String)>[];
  Completer<void>? gate;

  @override
  Future<List<AppNotification>> list() async {
    final result = items;
    await gate?.future;
    final error = failure;
    if (error != null) throw error;
    return result;
  }

  @override
  Future<AppNotification> publish({
    required String title,
    required String description,
  }) async {
    final error = failure;
    if (error != null) throw error;
    published.add((title, description));
    return AppNotification(
      uuid: 'new',
      title: title,
      description: description,
      createdAt: DateTime(2026, 6),
    );
  }

  Object? photoFailure;
  final photos = <String>[];

  @override
  Future<Uint8List> photo(String path) async {
    photos.add(path);
    final error = photoFailure;
    if (error != null) throw error;
    return base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
  }

  @override
  Future<void> archive(String uuid) async {
    archived.add(uuid);
    final error = archiveFailure;
    if (error != null) throw error;
  }

  @override
  Set<String> readIds(int userId) => saved[userId] ?? {};

  @override
  Future<void> saveReadIds(int userId, Set<String> ids) async =>
      saved[userId] = ids;
}

class FakeNotificationsLive implements NotificationsLive {
  final receivedController = StreamController<AppNotification>.broadcast();
  final topicsController = StreamController<String>.broadcast();
  final connectedController = StreamController<void>.broadcast();
  int connects = 0;
  int disconnects = 0;

  @override
  Stream<AppNotification> get received => receivedController.stream;

  @override
  Stream<String> get topics => topicsController.stream;

  @override
  Stream<void> get connected => connectedController.stream;

  @override
  Future<void> connect() async => connects++;

  @override
  Future<void> disconnect() async => disconnects++;
}
