import 'package:intl/intl.dart';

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

String muteLabel(DateTime? until, {DateTime? now}) {
  if (until == null) return '';
  if (until.year >= 2099) return 'навсегда';
  final today = now ?? DateTime.now();
  final time = DateFormat('HH:mm').format(until);
  bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  if (sameDay(until, today)) return 'до $time';
  if (sameDay(until, DateTime(today.year, today.month, today.day + 1))) {
    return 'до завтра, $time';
  }
  return 'до ${DateFormat('d MMM', 'ru').format(until)}, $time';
}

const muteOptions = <(int, String)>[
  (60, 'На 1 час'),
  (8 * 60, 'На 8 часов'),
  (24 * 60, 'На 1 день'),
  (7 * 24 * 60, 'На неделю'),
  (0, 'Навсегда'),
];

String messagePreview(ChatMessage message) {
  if (message.isDeleted) return 'Сообщение удалено';
  final kind = message.messageKind;
  final checklist = message.checklist;
  if (checklist != null || kind == 'checklist') {
    final title = (checklist?.title ?? message.body).trim();
    return title.isEmpty ? 'Чеклист' : 'Чеклист: $title';
  }
  final poll = message.poll;
  if (poll != null || kind == 'poll' || kind == 'quiz') {
    final label = poll?.isQuiz ?? kind == 'quiz' ? 'Викторина' : 'Опрос';
    final question = (poll?.question ?? message.body).trim();
    return question.isEmpty ? label : '$label: $question';
  }
  final text = formatMessagePreview(message.body);
  if (text.isNotEmpty) return text;
  return message.attachments.isEmpty ? '' : 'Файл';
}

bool messageMatches(ChatMessage message, String author, String query) {
  final needle = query.trim().toLowerCase();
  if (needle.isEmpty || message.isDeleted) return false;
  final poll = message.poll;
  final checklist = message.checklist;
  return [
    author,
    formatMessagePreview(message.body),
    ?poll?.question,
    if (poll != null)
      for (final option in poll.options) option.text,
    ?checklist?.title,
    if (checklist != null)
      for (final task in checklist.tasks) task.text,
    for (final attachment in message.attachments) attachment.fileName,
  ].any((text) => text.toLowerCase().contains(needle));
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
  final body = messagePreview(last);
  final text = '$prefix${body.isEmpty ? '…' : body}';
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
