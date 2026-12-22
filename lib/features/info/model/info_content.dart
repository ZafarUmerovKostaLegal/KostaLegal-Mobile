import 'package:flutter/material.dart';

enum InfoCardTone { blue, violet, green, orange }

class InfoContentCard {
  const InfoContentCard({
    required this.title,
    required this.body,
    required this.icon,
    required this.tone,
    this.mailto,
  });

  final String title;
  final String body;
  final IconData icon;
  final InfoCardTone tone;
  final String? mailto;
}

({Color fg, Color bg, Color border}) infoToneColors(
  InfoCardTone tone,
  Brightness brightness,
) {
  final dark = brightness == Brightness.dark;
  switch (tone) {
    case InfoCardTone.blue:
      return (
        fg: dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
        bg: dark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF),
        border: dark ? const Color(0xFF334155) : const Color(0xFFBFDBFE),
      );
    case InfoCardTone.violet:
      return (
        fg: dark ? const Color(0xFFC4B5FD) : const Color(0xFF6D28D9),
        bg: dark ? const Color(0xFF2E1065) : const Color(0xFFF5F3FF),
        border: dark ? const Color(0xFF4C1D95) : const Color(0xFFDDD6FE),
      );
    case InfoCardTone.green:
      return (
        fg: dark ? const Color(0xFF86EFAC) : const Color(0xFF15803D),
        bg: dark ? const Color(0xFF14532D) : const Color(0xFFF0FDF4),
        border: dark ? const Color(0xFF166534) : const Color(0xFFBBF7D0),
      );
    case InfoCardTone.orange:
      return (
        fg: dark ? const Color(0xFFFCD34D) : const Color(0xFFC2410C),
        bg: dark ? const Color(0xFF7C2D12) : const Color(0xFFFFF7ED),
        border: dark ? const Color(0xFF9A3412) : const Color(0xFFFED7AA),
      );
  }
}
