import 'package:flutter/cupertino.dart' show CupertinoPage;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../../core/router/app_routes.dart';
import '../../features/chat/chat_page.dart';
import '../../features/chats/chat_list_page.dart';
import '../../features/home/empty_pane.dart';
import '../../features/home/home_shell.dart';
import '../../features/settings/settings_menu.dart';
import '../../features/settings/settings_section.dart';
import '../../features/settings/settings_section_page.dart';
import '../../state/settings_cubit.dart';
import '../adaptive.dart';
import '../motion.dart';

abstract final class Routes {
  static const String home = AppRoutes.home;

  static const String chats = AppRoutes.kostaDaily;
  static const String settings = '${AppRoutes.kostaDaily}/settings';

  static String chat(String chatId) => '${AppRoutes.kostaDaily}/chats/$chatId';

  static String settingsSection(SettingsSection section) =>
      '$settings/${section.name}';

  static final List<String> _base = Uri.parse(
    AppRoutes.kostaDaily,
  ).pathSegments;

  static List<String> _rest(Uri uri) {
    final s = uri.pathSegments;
    if (s.length < _base.length) return const [];
    for (var i = 0; i < _base.length; i++) {
      if (s[i] != _base[i]) return const [];
    }
    return s.sublist(_base.length);
  }

  static String? chatIdOf(Uri uri) {
    final s = _rest(uri);
    return s.length >= 2 && s.first == 'chats' ? s[1] : null;
  }

  static bool isSettings(Uri uri) {
    final s = _rest(uri);
    return s.isNotEmpty && s.first == 'settings';
  }

  static SettingsSection? settingsSectionOf(Uri uri) {
    final s = _rest(uri);
    return s.length >= 2 && s.first == 'settings'
        ? SettingsSection.byName(s[1])
        : null;
  }
}

RouteBase kostaDailyRoutes({
  required Widget Function(
    BuildContext context,
    GoRouterState state,
    Widget child,
  )
  shell,
}) {
  return ShellRoute(
    builder: (context, state, child) =>
        shell(context, state, HomeShell(uri: state.uri, child: child)),
    routes: [
      GoRoute(
        path: Routes.chats,
        pageBuilder: (context, state) {
          return _page(
            context,
            key: state.pageKey,
            child: AdaptivePane(
              narrow: const ChatListPage(),
              wide: EmptyPane(
                title: 'Kosta Daily',
                subtitle: 'Выберите чат, чтобы начать переписку',
                blank: Routes.chatIdOf(state.uri) != null,
              ),
            ),
          );
        },
        routes: [
          GoRoute(
            path: 'chats/:chatId',
            pageBuilder: (context, state) {
              final chatId = state.pathParameters['chatId']!;
              return _page(
                context,
                key: ValueKey<String>('chat-$chatId'),
                detail: true,
                child: ChatPage(chatId: chatId),
              );
            },
          ),
          GoRoute(
            path: 'settings',
            pageBuilder: (context, state) => _page(
              context,
              key: state.pageKey,
              detail: true,
              child: AdaptivePane(
                narrow: const SettingsMenu(),
                wide: EmptyPane(
                  title: 'Настройки',
                  subtitle: 'Выберите раздел слева',
                  blank: Routes.settingsSectionOf(state.uri) != null,
                ),
              ),
            ),
            routes: [
              GoRoute(
                path: ':section',
                pageBuilder: (context, state) {
                  final section =
                      SettingsSection.byName(state.pathParameters['section']) ??
                      SettingsSection.profile;
                  return _page(
                    context,
                    key: ValueKey<String>('settings-${section.name}'),
                    detail: true,
                    child: SettingsSectionPage(section: section),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

Page<void> _page(
  BuildContext context, {
  required LocalKey key,
  required Widget child,
  bool detail = false,
}) {
  final wide = Adaptive.isWide(context);
  final animate = context.read<SettingsCubit>().state.animations;
  if (detail && Adaptive.isIOS && !wide) {
    return CupertinoPage<void>(key: key, child: child);
  }
  if (!animate || wide) return NoTransitionPage<void>(key: key, child: child);
  return detail
      ? slidePage(key: key, child: child)
      : fadePage(key: key, child: child);
}

class AdaptivePane extends StatelessWidget {
  const AdaptivePane({super.key, required this.narrow, required this.wide});

  final Widget narrow;
  final Widget wide;

  @override
  Widget build(BuildContext context) =>
      Adaptive.isWide(context) ? wide : narrow;
}
