import '../../../core/auth/org_roles.dart';
import 'app_notification.dart';

const notificationTitleLimit = 200;

final _ticketMark = RegExp(
  r'\(?\s*ticket:\s*([0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})\s*\)?',
);
final _expenseMark = RegExp(
  r'заявк[аиуе]\s+(?:№\s*)?([A-Za-z0-9][A-Za-z0-9_-]*)',
  caseSensitive: false,
  unicode: true,
);

bool canPublishNotifications(String? role, [String? position]) =>
    hasPartnerAccess(role, position) ||
    isOfficeManagerRole(role) ||
    normalizeOrgRoleKey(role) == 'it отдел';

String? notificationProblem({
  required String title,
  required String description,
}) {
  if (title.trim().isEmpty) return 'Укажите заголовок';
  if (description.trim().isEmpty) return 'Напишите текст уведомления';
  return null;
}

String notificationText(AppNotification item) =>
    item.description.replaceAll(_ticketMark, '').trim();

String? notificationTicket(AppNotification item) =>
    _ticketMark.firstMatch('${item.title}\n${item.description}')?.group(1);

String? notificationExpense(AppNotification item) =>
    _expenseMark.firstMatch('${item.title}\n${item.description}')?.group(1);

List<AppNotification> sortedNotifications(Iterable<AppNotification> items) {
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  final byId = {
    for (final item in items)
      if (!item.archived) item.uuid: item,
  };
  return byId.values.toList()
    ..sort((a, b) => (b.createdAt ?? epoch).compareTo(a.createdAt ?? epoch));
}

List<AppNotification> matchingNotifications(
  List<AppNotification> items,
  String query,
) {
  final needle = normalizeOrgRoleKey(query);
  if (needle.isEmpty) return items;
  return [
    for (final item in items)
      if (normalizeOrgRoleKey(
        '${item.title} ${item.description}',
      ).contains(needle))
        item,
  ];
}
