import '../domain/app_notification.dart';

AppNotification? parseNotification(Object? raw) {
  if (raw is! Map) return null;
  final uuid = '${raw['uuid'] ?? raw['id'] ?? ''}'.trim();
  if (uuid.isEmpty) return null;
  final title = '${raw['title'] ?? ''}'.trim();
  final photo = '${raw['photo_path'] ?? raw['photoPath'] ?? ''}'.trim();
  final type = '${raw['notification_type'] ?? raw['notificationType'] ?? ''}'
      .trim();
  return AppNotification(
    uuid: uuid,
    title: title.isEmpty ? 'Уведомление' : title,
    description: '${raw['description'] ?? ''}'.trim(),
    type: type.isEmpty ? 'general' : type,
    recipientId: int.tryParse(
      '${raw['recipient_user_id'] ?? raw['recipientUserId'] ?? ''}',
    ),
    createdAt: _utc(raw['created_at'] ?? raw['createdAt']),
    archived: (raw['is_archived'] ?? raw['isArchived']) == true,
    photoPath: photo.isEmpty ? null : photo,
  );
}

List<AppNotification> parseNotifications(Object? raw) => [
  if (raw is List)
    for (final row in raw) ?parseNotification(row),
];

DateTime? _utc(Object? raw) {
  final parsed = DateTime.tryParse('${raw ?? ''}');
  if (parsed == null || parsed.isUtc) return parsed?.toLocal();
  return DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day,
    parsed.hour,
    parsed.minute,
    parsed.second,
    parsed.millisecond,
  ).toLocal();
}
