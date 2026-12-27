import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../../core/widgets/app_icon.dart';
import '../../core/router/app_router.dart';
import '../../models/models.dart';
import '../../state/chats_cubit.dart';
import '../../state/settings_cubit.dart';
import '../../widgets/avatar.dart';
import '../../widgets/kosta_logo.dart';
import '../chats/new_chat_panel.dart';
import '../contacts/contacts_panel.dart';
import '../settings/settings_section.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = context.watch<SettingsCubit>().state;
    final me = context.select<ChatsCubit, String>((c) => c.state.me.name);
    final hasSaved = context.select<ChatsCubit, bool>(
      (c) => c.state.chats.any((chat) => chat.type == ChatType.saved),
    );
    final phone = s.text(K.profilePhone).trim();
    final username = s.text(K.profileUsername).trim();

    void run(VoidCallback action) {
      Scaffold.of(context).closeDrawer();
      action();
    }

    Widget item(IconData icon, String title, VoidCallback onTap) {
      return ListTile(
        leading: AppIcon(icon, size: 24),
        title: Text(title),
        onTap: () => run(onTap),
      );
    }

    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => run(
                () =>
                    context.go(Routes.settingsSection(SettingsSection.profile)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Avatar(
                      label: me,
                      color: s.accent,
                      size: 64,
                      imagePath: s.profileAvatar,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      me,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      phone.isNotEmpty
                          ? phone
                          : (username.isNotEmpty
                                ? '@$username'
                                : s.text(K.profileRole)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                primary: false,
                padding: const EdgeInsets.symmetric(vertical: 6),
                children: [
                  item(
                    Icons.grid_view_rounded,
                    'Все разделы',
                    () => context.go(Routes.home),
                  ),
                  item(
                    Icons.group_outlined,
                    'Создать группу',
                    () => showNewChat(context, channel: false),
                  ),
                  item(
                    Icons.campaign_outlined,
                    'Создать канал',
                    () => showNewChat(context, channel: true),
                  ),
                  item(
                    Icons.person_outline_rounded,
                    'Контакты',
                    () => showContacts(context),
                  ),
                  if (hasSaved)
                    item(Icons.bookmark_border_rounded, 'Избранное', () {
                      final chats = context.read<ChatsCubit>().state.chats;
                      for (final c in chats) {
                        if (c.type == ChatType.saved) {
                          context.go(Routes.chat(c.id));
                          return;
                        }
                      }
                    }),
                  item(
                    Icons.settings_outlined,
                    'Настройки',
                    () => context.go(Routes.settings),
                  ),
                  SwitchListTile.adaptive(
                    secondary: const AppIcon(
                      Icons.dark_mode_outlined,
                      size: 24,
                    ),
                    title: const Text('Ночной режим'),
                    value: isDark,
                    onChanged: (v) => context
                        .read<SettingsCubit>()
                        .setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              child: Row(
                children: [
                  const KostaLogo(height: 30),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kosta Daily',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Версия 0.1.0',
                        style: TextStyle(
                          fontSize: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
