import 'chat_timeline.dart';
import 'entities/chat_entities.dart';

export 'chat_timeline.dart' show dmOtherUserId;

const kostaDailySlug = 'kosta-daily';

const companyChannelHint =
    'Общий канал для новостей офиса, координации и быстрых вопросов. Сообщения видны всем сотрудникам.';

String resolveRoomTitle(
  ChatRoom room,
  int meId,
  String Function(int id) labelByUserId,
) {
  if (room.isCompanyChannel || room.slug == kostaDailySlug) {
    return 'Kosta Daily';
  }
  if (room.roomType == 'dm') {
    final other = dmOtherUserId(room, meId);
    if (other != null) return labelByUserId(other);
  }
  final t = room.title.trim();
  return t.isEmpty ? 'Чат ${room.id}' : t;
}

String roomSubtitle(ChatRoom room) {
  if (room.isCompanyChannel) return 'общий чат';
  if (room.roomType == 'channel') {
    return room.canPost ? 'канал · админ' : 'канал · только чтение';
  }
  if (room.roomType == 'dm') return 'личные сообщения';
  if (room.roomType == 'group') return 'группа';
  return 'чат';
}

String formatMessagePreview(String body) {
  final t = body.trim();
  if (t.startsWith('kd:sticker:')) return 'Стикер';
  if (t.startsWith('kd:gif:')) return 'GIF';
  return t;
}

String lastMessagePreview(
  ChatRoom room,
  int meId,
  String Function(int id) labelByUserId,
) {
  final last = room.lastMessage;
  if (last == null || last.isDeleted) return 'Нет сообщений';
  final prefix = last.authorUserId == meId
      ? 'Вы: '
      : room.roomType != 'dm'
      ? '${labelByUserId(last.authorUserId).split(' ').first}: '
      : '';
  final hasFile = last.attachments.isNotEmpty;
  final body = last.body.trim().isNotEmpty
      ? formatMessagePreview(last.body)
      : (hasFile ? '📎 Файл' : '…');
  final text = '$prefix$body';
  return text.length > 60 ? '${text.substring(0, 57)}…' : text;
}

String formatChatTime(DateTime? date) {
  if (date == null) return '';
  final now = DateTime.now();
  final d = date.toLocal();
  final sameDay =
      d.year == now.year && d.month == now.month && d.day == now.day;
  if (sameDay) {
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
  final yesterday = now.subtract(const Duration(days: 1));
  if (d.year == yesterday.year &&
      d.month == yesterday.month &&
      d.day == yesterday.day) {
    return 'Вчера';
  }
  return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
}

String formatDateLabel(DateTime date) {
  final now = DateTime.now();
  final d = date.toLocal();
  if (d.year == now.year && d.month == now.month && d.day == now.day) {
    return 'Сегодня';
  }
  final yesterday = now.subtract(const Duration(days: 1));
  if (d.year == yesterday.year &&
      d.month == yesterday.month &&
      d.day == yesterday.day) {
    return 'Вчера';
  }
  const months = [
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

String formatBubbleTime(DateTime? date) {
  if (date == null) return '';
  final d = date.toLocal();
  return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

int avatarColorSeed(String title) {
  var hash = 0;
  for (final cu in title.codeUnits) {
    hash = (hash * 31 + cu) & 0x7fffffff;
  }
  return hash;
}
