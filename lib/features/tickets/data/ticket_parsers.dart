import '../domain/entities/ticket.dart';
import '../domain/entities/ticket_partner.dart';

int _num(Map<String, dynamic> o, String a, String b, [int fallback = 0]) {
  final v = o[a] ?? o[b];
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? fallback;
}

String _str(
  Map<String, dynamic> o,
  String a,
  String b, [
  String fallback = '',
]) {
  final v = o[a] ?? o[b];
  return v is String ? v : (v == null ? fallback : '$v');
}

String? _strOrNull(Map<String, dynamic> o, String a, String b) {
  final v = o[a] ?? o[b];
  if (v == null) return null;
  if (v is String) return v;
  return '$v';
}

bool _bool(Map<String, dynamic> o, String a, String b) {
  final v = o[a] ?? o[b];
  return v == true;
}

DateTime? _date(Map<String, dynamic> o, String a, String b) {
  final raw = _strOrNull(o, a, b);
  if (raw == null || raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}

Ticket parseTicket(Map<String, dynamic> raw) {
  return Ticket(
    id: _num(raw, 'id', 'id'),
    uuid: _str(raw, 'uuid', 'uuid'),
    theme: _str(raw, 'theme', 'theme'),
    description: _str(raw, 'description', 'description'),
    attachmentPath: _strOrNull(raw, 'attachment_path', 'attachmentPath'),
    status: _str(raw, 'status', 'status'),
    createdByUserId: _num(raw, 'created_by_user_id', 'createdByUserId'),
    createdAt: _date(raw, 'created_at', 'createdAt'),
    category: _str(raw, 'category', 'category'),
    priority: _str(raw, 'priority', 'priority'),
    isArchived: _bool(raw, 'is_archived', 'isArchived'),
    partnerUserId: switch (_num(raw, 'partner_user_id', 'partnerUserId')) {
      > 0 && final id => id,
      _ => null,
    },
    rejectionComment: _str(raw, 'rejection_comment', 'rejectionComment'),
  );
}

TicketComment parseComment(Map<String, dynamic> raw) {
  return TicketComment(
    id: _num(raw, 'id', 'id'),
    ticketId: _num(raw, 'ticket_id', 'ticketId'),
    userId: _num(raw, 'user_id', 'userId'),
    content: _str(raw, 'content', 'content'),
    createdAt: _date(raw, 'created_at', 'createdAt'),
    updatedAt: _date(raw, 'updated_at', 'updatedAt'),
  );
}

TicketPartner? parseTicketPartner(Map<String, dynamic> raw) {
  final id = _num(raw, 'id', 'id');
  if (id <= 0) return null;
  final email = _str(raw, 'email', 'email').trim();
  final name = _str(raw, 'display_name', 'displayName').trim();
  return TicketPartner(
    id: id,
    name: name.isNotEmpty
        ? name
        : email.isNotEmpty
        ? email
        : 'Партнёр №$id',
    email: email,
  );
}

TicketLookupItem parseLookup(Map<String, dynamic> raw) {
  return TicketLookupItem(
    value: _str(raw, 'value', 'value'),
    label: _str(raw, 'label', 'label', _str(raw, 'value', 'value')),
  );
}
