import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/adaptive.dart';
import '../../core/router/app_router.dart';
import '../../state/settings_cubit.dart';
import '../chats/chat_list_page.dart';
import '../settings/settings_menu.dart';
import 'app_drawer.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.uri, required this.child});

  final Uri uri;

  final Widget child;

  static void openMenu(BuildContext context) {
    context
        .findAncestorStateOfType<_HomeShellState>()
        ?._scaffold
        .currentState
        ?.openDrawer();
  }

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final GlobalKey<ScaffoldState> _scaffold = GlobalKey<ScaffoldState>();

  double? _dragWidth;

  String? get _chatId => Routes.chatIdOf(widget.uri);
  bool get _inSettings => Routes.isSettings(widget.uri);

  @override
  Widget build(BuildContext context) {
    final wide = Adaptive.isWide(context);
    return Scaffold(
      key: _scaffold,
      resizeToAvoidBottomInset: false,
      drawer: const AppDrawer(),
      drawerEnableOpenDragGesture:
          !Adaptive.isDesktop && (wide || widget.uri.path == Routes.chats),
      body: wide ? _buildWide(context) : widget.child,
    );
  }

  Widget _buildWide(BuildContext context) {
    final saved = context.select<SettingsCubit, double>(
      (c) => c.state.listWidth,
    );
    final screen = MediaQuery.sizeOf(context).width;
    const minWidth = 280.0;
    final maxWidth = math.max(minWidth, math.min(600.0, screen * 0.5));
    final width = (_dragWidth ?? saved).clamp(minWidth, maxWidth).toDouble();

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_chatId != null) {
            context.go(Routes.chats);
          } else {
            context.go(Routes.home);
          }
        },
      },
      child: Row(
        children: [
          SizedBox(
            width: width,
            child: IndexedStack(
              index: _inSettings ? 1 : 0,
              children: [
                ChatListPage(selectedChatId: _chatId),
                SettingsMenu(selected: Routes.settingsSectionOf(widget.uri)),
              ],
            ),
          ),
          _ResizeHandle(
            onDrag: (dx) => setState(() {
              _dragWidth = (width + dx).clamp(minWidth, maxWidth).toDouble();
            }),
            onEnd: () {
              final w = _dragWidth;
              if (w != null) context.read<SettingsCubit>().set(K.listWidth, w);
              setState(() => _dragWidth = null);
            },
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}

class _ResizeHandle extends StatelessWidget {
  const _ResizeHandle({required this.onDrag, required this.onEnd});

  final ValueChanged<double> onDrag;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (d) => onDrag(d.delta.dx),
        onHorizontalDragEnd: (_) => onEnd(),
        onHorizontalDragCancel: onEnd,
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surface,
          child: const SizedBox(
            width: 5,
            child: Center(child: VerticalDivider(width: 1)),
          ),
        ),
      ),
    );
  }
}
