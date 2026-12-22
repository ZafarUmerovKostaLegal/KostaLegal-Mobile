import 'package:flutter/material.dart';

enum SettingsSection {
  profile('Мой аккаунт', Icons.account_circle_outlined),
  notifications('Уведомления и звуки', Icons.notifications_none_rounded),
  privacy('Конфиденциальность', Icons.lock_outline_rounded),
  chats('Настройки чатов', Icons.chat_bubble_outline_rounded),
  folders('Папки с чатами', Icons.folder_outlined),
  advanced('Продвинутые настройки', Icons.tune_rounded);

  const SettingsSection(this.title, this.icon);

  final String title;
  final IconData icon;

  static SettingsSection? byName(String? name) {
    for (final s in values) {
      if (s.name == name) return s;
    }
    return null;
  }
}
