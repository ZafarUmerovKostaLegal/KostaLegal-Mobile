import '../entities/ticket.dart';

enum TicketStatusKind { open, closed, inProgress, approval, impossible }

bool isTicketOnApproval(Ticket ticket) =>
    ticketStatusKind(ticket.status) == TicketStatusKind.approval;

bool canDecideTicket(Ticket ticket, int meId) =>
    isTicketOnApproval(ticket) && ticket.partnerUserId == meId;

String visibleRejection(Ticket ticket) =>
    isTicketOnApproval(ticket) ? '' : ticket.rejectionComment.trim();

enum TicketPriorityKind { high, medium, low }

enum TicketStatsBucket { open, inProgress, closed, impossible }

TicketStatusKind ticketStatusKind(String status) {
  final s = status.toLowerCase().trim();
  if (s == 'closed' ||
      s.contains('закрыт') ||
      s.contains('resolved') ||
      s.contains('done')) {
    if (s.contains('не закрыт')) return TicketStatusKind.open;
    return TicketStatusKind.closed;
  }
  if (s == 'in_progress' ||
      s.contains('in-progress') ||
      s.contains('progress') ||
      s.contains('в работе') ||
      s.contains('прогресс')) {
    return TicketStatusKind.inProgress;
  }
  if (s == 'impossible' ||
      s.contains('impossible') ||
      s.contains('невозмож') ||
      s.contains('отклон') ||
      s.contains('reject')) {
    return TicketStatusKind.impossible;
  }
  if (s == 'approval' || s.contains('approval') || s.contains('соглас')) {
    return TicketStatusKind.approval;
  }
  return TicketStatusKind.open;
}

TicketPriorityKind ticketPriorityKind(String priority) {
  final p = priority.toLowerCase().trim();
  if (p == 'high' ||
      p.contains('высок') ||
      p.contains('крит') ||
      p.contains('critical')) {
    return TicketPriorityKind.high;
  }
  if (p == 'low' || p.contains('низк')) {
    return TicketPriorityKind.low;
  }
  return TicketPriorityKind.medium;
}

TicketStatsBucket ticketStatsBucket(String status) {
  switch (ticketStatusKind(status)) {
    case TicketStatusKind.closed:
      return TicketStatsBucket.closed;
    case TicketStatusKind.inProgress:
      return TicketStatsBucket.inProgress;
    case TicketStatusKind.impossible:
      return TicketStatsBucket.impossible;
    case TicketStatusKind.open:
    case TicketStatusKind.approval:
      return TicketStatsBucket.open;
  }
}

class TicketStats {
  const TicketStats({
    required this.total,
    required this.inProgress,
    required this.closed,
    required this.impossible,
  });

  final int total;
  final int inProgress;
  final int closed;
  final int impossible;
}

const ticketCategories = <String>[
  'Техника',
  'Сеть',
  'Программное обеспечение',
  'Оборудование',
  'Доступы',
  'Общее',
];

String resolveDefaultTicketPriority(List<TicketLookupItem> priorities) {
  if (priorities.isNotEmpty) {
    for (final p in priorities) {
      final v = p.value.toLowerCase();
      final l = p.label.toLowerCase();
      if (v == 'medium' || v.contains('средн') || l.contains('средн')) {
        return p.value;
      }
    }
    return priorities.first.value;
  }
  return 'Средний';
}
