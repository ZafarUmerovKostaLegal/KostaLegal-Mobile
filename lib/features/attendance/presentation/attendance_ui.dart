import 'package:flutter/material.dart';

import '../domain/entities/attendance_status.dart';

extension AttendanceStatusUi on AttendanceStatus {
  String get label => switch (this) {
    AttendanceStatus.presentOnTime => 'Вовремя',
    AttendanceStatus.late => 'Опоздания',
    AttendanceStatus.absent => 'Отсутствуют',
  };

  String get personLabel => switch (this) {
    AttendanceStatus.presentOnTime => 'Вовремя',
    AttendanceStatus.late => 'Опоздал',
    AttendanceStatus.absent => 'Не пришёл',
  };

  Color get color => switch (this) {
    AttendanceStatus.presentOnTime => const Color(0xFF16A34A),
    AttendanceStatus.late => const Color(0xFFD97706),
    AttendanceStatus.absent => const Color(0xFFDC2626),
  };

  IconData get icon => switch (this) {
    AttendanceStatus.presentOnTime => Icons.check_circle_outline_rounded,
    AttendanceStatus.late => Icons.schedule_rounded,
    AttendanceStatus.absent => Icons.person_off_outlined,
  };
}

Color softOf(BuildContext context, Color color) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return color.withValues(alpha: dark ? 0.22 : 0.10);
}

String initialsOf(String name) {
  final parts = name
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty && RegExp(r'\p{L}', unicode: true).hasMatch(p))
      .toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first;
  final second = parts.length > 1 ? parts[1].characters.first : '';
  return (first + second).toUpperCase();
}
