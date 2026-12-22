import 'package:flutter/material.dart';

extension TtPalette on ColorScheme {
  Color _pick(Color light, Color dark) =>
      brightness == Brightness.dark ? dark : light;

  Color get ttBorder => _pick(const Color(0xFFE2E8F0), outlineVariant);
  Color get ttTrack => _pick(const Color(0xFFF1F5F9), surfaceContainerHigh);
  Color get ttSubtle => _pick(const Color(0xFFF8FAFC), surfaceContainerLow);

  Color get ttTextStrong => _pick(const Color(0xFF0F172A), onSurface);
  Color get ttTextMedium => _pick(const Color(0xFF475569), onSurfaceVariant);
  Color get ttTextMuted => _pick(const Color(0xFF64748B), onSurfaceVariant);
  Color get ttTextSoft =>
      _pick(const Color(0xFF94A3B8), onSurfaceVariant.withValues(alpha: 0.75));
  Color get ttTextFaint =>
      _pick(const Color(0xFFCBD5E1), onSurfaceVariant.withValues(alpha: 0.5));

  Color get ttAccentSoft => _pick(
    const Color(0xFFEEF2FF),
    Color.alphaBlend(primary.withValues(alpha: 0.18), surface),
  );
  Color get ttAccentBorder =>
      _pick(const Color(0xFFC7D2FE), primary.withValues(alpha: 0.4));
  Color get ttOnAccentSoft =>
      _pick(const Color(0xFF3730A3), const Color(0xFFC7D2FE));
  Color get ttOnAccentStrong =>
      _pick(const Color(0xFF1E1B4B), const Color(0xFFE0E7FF));

  Color get ttWarningSoft =>
      _pick(const Color(0xFFFFF7ED), const Color(0xFF33200F));
  Color get ttWarningIcon =>
      _pick(const Color(0xFFC2410C), const Color(0xFFFB923C));
  Color get ttOnWarningSoft =>
      _pick(const Color(0xFF9A3412), const Color(0xFFFDBA74));

  Color get ttClosedSoft =>
      _pick(const Color(0xFFFEF3C7), const Color(0xFF3A2E0B));
  Color get ttClosedBorder =>
      _pick(const Color(0xFFFCD34D), const Color(0xFF7A5C12));
  Color get ttOnClosedSoft =>
      _pick(const Color(0xFF92400E), const Color(0xFFFCD34D));
}
