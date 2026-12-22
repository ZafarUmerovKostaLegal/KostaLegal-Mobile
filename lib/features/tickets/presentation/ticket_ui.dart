import 'package:flutter/material.dart';

import '../domain/utils/ticket_rules.dart';

export '../domain/utils/ticket_rules.dart';

Color ticketStatusColor(String status) {
  switch (ticketStatusKind(status)) {
    case TicketStatusKind.closed:
      return const Color(0xFF16A34A);
    case TicketStatusKind.inProgress:
      return const Color(0xFFF59E0B);
    case TicketStatusKind.impossible:
      return const Color(0xFFEF4444);
    case TicketStatusKind.approval:
      return const Color(0xFF8B5CF6);
    case TicketStatusKind.open:
      return const Color(0xFF4F46E5);
  }
}

Color ticketPriorityColor(String priority) {
  switch (ticketPriorityKind(priority)) {
    case TicketPriorityKind.high:
      return const Color(0xFFDC2626);
    case TicketPriorityKind.medium:
      return const Color(0xFFF59E0B);
    case TicketPriorityKind.low:
      return const Color(0xFF94A3B8);
  }
}

Color ticketPriorityChipColor(String priority) {
  switch (ticketPriorityKind(priority)) {
    case TicketPriorityKind.high:
      return const Color(0xFFB91C1C);
    case TicketPriorityKind.medium:
      return const Color(0xFFC2410C);
    case TicketPriorityKind.low:
      return const Color(0xFF15803D);
  }
}

({Color fg, Color bg, Color border}) ticketStatusIconColors(String status) {
  switch (ticketStatusKind(status)) {
    case TicketStatusKind.closed:
      return (
        fg: const Color(0xFF16A34A),
        bg: const Color(0xFFF0FDF4),
        border: const Color(0xFF86EFAC),
      );
    case TicketStatusKind.inProgress:
      return (
        fg: const Color(0xFFD97706),
        bg: const Color(0xFFFFFBEB),
        border: const Color(0xFFFCD34D),
      );
    case TicketStatusKind.impossible:
      return (
        fg: const Color(0xFFDC2626),
        bg: const Color(0xFFFEF2F2),
        border: const Color(0xFFFCA5A5),
      );
    case TicketStatusKind.approval:
    case TicketStatusKind.open:
      return (
        fg: const Color(0xFF4F46E5),
        bg: const Color(0xFFEFF6FF),
        border: const Color(0xFF93C5FD),
      );
  }
}

IconData ticketStatusIcon(String status) {
  switch (ticketStatusKind(status)) {
    case TicketStatusKind.closed:
      return Icons.check_rounded;
    case TicketStatusKind.impossible:
      return Icons.warning_amber_rounded;
    case TicketStatusKind.inProgress:
    case TicketStatusKind.approval:
    case TicketStatusKind.open:
      return Icons.info_outline_rounded;
  }
}

String formatTicketDate(DateTime? date) {
  if (date == null) return '';
  final d = date.toLocal();
  return '${d.day.toString().padLeft(2, '0')}.'
      '${d.month.toString().padLeft(2, '0')}.'
      '${d.year} '
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}';
}

String formatTicketDateShort(DateTime? date) {
  if (date == null) return '';
  final d = date.toLocal();
  return '${d.day.toString().padLeft(2, '0')}.'
      '${d.month.toString().padLeft(2, '0')}.'
      '${d.year.toString().substring(2)}';
}

String attachmentDisplayName(String? path) {
  if (path == null || path.trim().isEmpty) return '';
  final name = path.replaceAll('\\', '/').split('/').last;
  final uuidPrefix = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}[_-]?',
    caseSensitive: false,
  );
  return name.replaceFirst(uuidPrefix, '');
}
