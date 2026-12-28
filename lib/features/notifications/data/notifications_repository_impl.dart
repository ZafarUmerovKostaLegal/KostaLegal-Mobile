import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/app_notification.dart';
import '../domain/notifications_repository.dart';
import 'notification_parsers.dart';

const _base = '/api/v1/notifications';
const _pageSize = 50;

class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl({
    required ApiClient apiClient,
    required SharedPreferences preferences,
  }) : _api = apiClient,
       _prefs = preferences;

  final ApiClient _api;
  final SharedPreferences _prefs;

  String _key(int userId) => 'notifications.read.$userId';

  @override
  Future<List<AppNotification>> list() async {
    final response = await _api.get(
      _base,
      queryParameters: {'skip': '0', 'limit': '$_pageSize'},
    );
    return parseNotifications(jsonDecode(utf8.decode(response.bodyBytes)));
  }

  @override
  Future<AppNotification> publish({
    required String title,
    required String description,
  }) async {
    final response = await _api.post(
      _base,
      body: {'title': title.trim(), 'description': description.trim()},
    );
    return parseNotification(jsonDecode(utf8.decode(response.bodyBytes))) ??
        (throw const ServerException('Сервер не вернул уведомление'));
  }

  @override
  Future<Uint8List> photo(String path) async {
    final safe = path
        .replaceFirst(RegExp('^/?api/v1/media/'), '')
        .split('/')
        .where((part) => part.isNotEmpty && part != '.' && part != '..')
        .map(Uri.encodeComponent)
        .join('/');
    return (await _api.getBinary('/api/v1/media/$safe')).bodyBytes;
  }

  @override
  Future<void> archive(String uuid) => _api.post(
    '$_base/${Uri.encodeComponent(uuid)}/archive',
    body: {'is_archived': true},
  );

  @override
  Set<String> readIds(int userId) =>
      _prefs.getStringList(_key(userId))?.toSet() ?? {};

  @override
  Future<void> saveReadIds(int userId, Set<String> ids) =>
      _prefs.setStringList(_key(userId), ids.toList());
}
