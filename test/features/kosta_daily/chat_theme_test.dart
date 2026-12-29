import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/theme/app_theme.dart' as core;
import 'package:kosta_legal/features/kosta_daily/presentation/chat_ui/core/theme/app_theme.dart';
import 'package:kosta_legal/features/kosta_daily/presentation/settings/chat_settings_cubit.dart';

void main() {
  test('по умолчанию чат берёт цвета приложения', () {
    expect(const SettingsState().accent, core.AppTheme.brand);
    for (final (chat, app) in [
      (AppTheme.light(), core.AppTheme.light),
      (AppTheme.dark(), core.AppTheme.dark),
    ]) {
      expect(chat.colorScheme.primary, app.colorScheme.primary);
      expect(chat.colorScheme.surface, app.colorScheme.surface);
      expect(chat.colorScheme.outlineVariant, app.colorScheme.outlineVariant);
      expect(chat.appBarTheme.titleTextStyle?.fontFamily, 'Montserrat');
      expect(chat.extension<ChatColors>(), isNotNull);
    }
  });

  test('тёмно-синий акцент остаётся доступным, а индексы не сдвинуты', () {
    expect(kAccents.last.$2, const Color(0xFF1F3A5F));
    expect(kAccents[1].$2, const Color(0xFFC8242A));
    expect(kAccents[6].$2, const Color(0xFF1D5B6B));
  });

  test('выбранный акцент меняет основной цвет', () {
    const accent = Color(0xFFC8242A);
    expect(AppTheme.light(accent).colorScheme.primary, accent);
    expect(
      AppTheme.dark(accent).colorScheme.primary,
      Color.lerp(accent, Colors.white, 0.5),
    );
  });
}
