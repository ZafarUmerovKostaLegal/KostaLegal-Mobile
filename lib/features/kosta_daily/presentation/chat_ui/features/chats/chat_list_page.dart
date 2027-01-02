import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../../core/widgets/app_controls.dart';
import '../../../../../../core/widgets/app_toolbar_scaffold.dart';
import '../../../../../../core/widgets/app_icon.dart';
import '../../core/adaptive.dart';
import '../../core/format.dart';
import '../../core/motion.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../state/chats_cubit.dart';
import '../../state/settings_cubit.dart';
import '../../widgets/actions_menu.dart';
import '../../widgets/avatar.dart';
import '../../widgets/mute_sheet.dart';
import '../chat/chat_info_panel.dart';
import '../encryption/encryption_banner.dart';
import '../contacts/contacts_panel.dart';
import '../home/home_shell.dart';
import '../settings/settings_section.dart';
import 'new_chat_panel.dart';

class ChatListPage extends StatefulWidget {
  const ChatListPage({super.key, this.selectedChatId});

  final String? selectedChatId;

  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matchesQuery(Chat chat) {
    if (_query.isEmpty) return true;
    final query = _query.toLowerCase();
    return chat.title.toLowerCase().contains(query) ||
        (chat.last?.preview.toLowerCase().contains(query) ?? false);
  }

  bool _matchesColleague(AppUser user) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return user.name.toLowerCase().contains(q) ||
        user.email.toLowerCase().contains(q) ||
        user.role.toLowerCase().contains(q);
  }

  void _openColleague(AppUser user) {
    final chatId = context.read<ChatsCubit>().openDirect(user.id);
    if (chatId != null) context.go(Routes.chat(chatId));
  }

  Future<void> _create(BuildContext button) async {
    final box = button.findRenderObject()! as RenderBox;
    final result = await showActionsMenu(
      context,
      position: box.localToGlobal(box.size.bottomLeft(Offset.zero)),
      title: 'Новый чат',
      actions: const [
        MenuAction('direct', 'Личное сообщение', Icons.person_outline_rounded),
        MenuAction('group', 'Создать группу', Icons.group_outlined),
        MenuAction('channel', 'Создать канал', Icons.campaign_outlined),
      ],
    );
    if (!mounted || result == null) return;
    if (result == 'direct') {
      await showContacts(context);
    } else {
      await showNewChat(context, channel: result == 'channel');
    }
  }

  Future<void> _showFolderMenu(Offset position) async {
    final result = await showActionsMenu(
      context,
      position: position,
      actions: const [
        MenuAction('folders', 'Настроить папки', Icons.tune_rounded),
      ],
    );
    if (mounted && result == 'folders') {
      context.go(Routes.settingsSection(SettingsSection.folders));
    }
  }

  Future<void> _showChatMenu(Chat chat, Offset position) async {
    final cubit = context.read<ChatsCubit>();
    final result = await showActionsMenu(
      context,
      position: position,
      actions: [
        if (chat.room?.isCompanyChannel != true)
          MenuAction(
            'pin',
            chat.pinned ? 'Открепить' : 'Закрепить',
            Icons.push_pin_outlined,
          ),
        MenuAction(
          'mute',
          'Уведомления',
          chat.muted
              ? Icons.notifications_off_outlined
              : Icons.notifications_outlined,
        ),
        if (chat.room?.canManageGroup ?? false)
          const MenuAction(
            'delete',
            'Удалить группу',
            Icons.delete_outline,
            destructive: true,
          ),
      ],
    );
    if (!mounted) return;
    switch (result) {
      case 'pin':
        cubit.togglePin(chat.id);
      case 'mute':
        await showMuteOptions(context, chat);
      case 'delete':
        final ok = await confirmDeleteGroup(context, chat);
        if (!ok || !mounted) return;
        if (widget.selectedChatId == chat.id) context.go(Routes.chats);
        cubit.deleteChat(chat.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (folders, compact, animations, countMuted) = context
        .select<SettingsCubit, (List<ChatFolder>, bool, bool, bool)>(
          (c) => (
            c.state.visibleFolders,
            c.state.compactList,
            c.state.animations,
            c.state.flag(K.countMuted),
          ),
        );

    return AppToolbarScaffold(
      toolbar: AppToolbarRow(
        search: AppSearchField(
          controller: _search,
          hint: 'Поиск',
          onChanged: (v) => setState(() => _query = v.trim()),
        ),
        actions: [
          Builder(
            builder: (buttonContext) => AppToolButton(
              icon: Icons.add_rounded,
              tooltip: 'Новый чат',
              filled: true,
              onPressed: () => _create(buttonContext),
            ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'На главную',
                    icon: const AppIcon(Icons.arrow_back_rounded, size: 24),
                    color: scheme.onSurfaceVariant,
                    onPressed: () => context.go(Routes.home),
                  ),
                  IconButton(
                    tooltip: 'Меню',
                    icon: const AppIcon(Icons.menu_rounded, size: 26),
                    color: scheme.onSurfaceVariant,
                    onPressed: () => HomeShell.openMenu(context),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Kosta Daily',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const EncryptionBanner(),
            Expanded(
              child: BlocBuilder<ChatsCubit, ChatsState>(
                builder: (context, state) {
                  final found = state.sorted.where(_matchesQuery).toList();

                  Widget list(ChatFolder folder) {
                    final chats = found.where(folder.matches).toList();
                    if (chats.isEmpty) {
                      return _ListMessage(
                        icon: _query.isEmpty
                            ? Icons.chat_bubble_outline_rounded
                            : Icons.search_off_rounded,
                        title: _query.isEmpty
                            ? 'Здесь пока пусто'
                            : 'Ничего не найдено',
                      );
                    }
                    return RefreshIndicator.adaptive(
                      onRefresh: () async {
                        context.read<ChatsCubit>().refresh();
                        await Future<void>.delayed(
                          const Duration(milliseconds: 400),
                        );
                      },
                      child: ListView.builder(
                        key: PageStorageKey('folder-${folder.name}'),
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.only(
                          bottom: 12 + MediaQuery.paddingOf(context).bottom,
                        ),
                        itemCount: chats.length,
                        itemBuilder: (context, i) {
                          final chat = chats[i];
                          final last = chat.last;
                          return _ChatTile(
                            key: ValueKey(chat.id),
                            chat: chat,
                            compact: compact,
                            lastSenderName: last == null
                                ? null
                                : state.user(last.senderId)?.firstName,
                            selected: chat.id == widget.selectedChatId,
                            onTap: () => context.go(Routes.chat(chat.id)),
                            onMenu: (pos) => _showChatMenu(chat, pos),
                          );
                        },
                      ),
                    );
                  }

                  final colleagues = state.contacts
                      .where(_matchesColleague)
                      .toList();
                  Widget people() {
                    if (colleagues.isEmpty) {
                      return _ListMessage(
                        icon: _query.isEmpty
                            ? Icons.group_outlined
                            : Icons.search_off_rounded,
                        title: _query.isEmpty
                            ? 'Список сотрудников загружается…'
                            : 'Никого не найдено',
                      );
                    }
                    return ListView.builder(
                      key: const PageStorageKey('colleagues'),
                      padding: EdgeInsets.only(
                        bottom: 12 + MediaQuery.paddingOf(context).bottom,
                      ),
                      itemCount: colleagues.length,
                      itemBuilder: (context, i) => _ColleagueTile(
                        key: ValueKey('colleague-${colleagues[i].id}'),
                        user: colleagues[i],
                        onTap: () => _openColleague(colleagues[i]),
                      ),
                    );
                  }

                  int unreadIn(ChatFolder f) => state.chats
                      .where(
                        (c) =>
                            c.unread > 0 &&
                            (countMuted || !c.muted) &&
                            f.matches(c),
                      )
                      .length;

                  return DefaultTabController(
                    key: ValueKey(
                      '${folders.map((f) => f.name).join(',')},people',
                    ),
                    length: folders.length + 1,
                    animationDuration: animations
                        ? kTabScrollDuration
                        : Duration.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GestureDetector(
                          onSecondaryTapUp: (d) =>
                              _showFolderMenu(d.globalPosition),
                          onLongPressStart: Adaptive.isDesktop
                              ? null
                              : (d) => _showFolderMenu(d.globalPosition),
                          child: TabBar(
                            isScrollable: true,
                            tabAlignment: TabAlignment.start,
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                            labelPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                            ),
                            indicatorSize: TabBarIndicatorSize.tab,
                            indicator: ShapeDecoration(
                              color: scheme.primary.withValues(alpha: 0.12),
                              shape: StadiumBorder(
                                side: BorderSide(
                                  color: scheme.primary.withValues(alpha: 0.5),
                                ),
                              ),
                            ),
                            dividerHeight: 0,
                            labelColor: scheme.primary,
                            unselectedLabelColor: scheme.onSurfaceVariant,
                            labelStyle: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                            unselectedLabelStyle: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                            splashBorderRadius: BorderRadius.circular(20),
                            tabs: [
                              for (final (i, f) in folders.indexed) ...[
                                Tab(
                                  height: 38,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        folders.length < 2 ? 'Чаты' : f.label,
                                      ),
                                      if (unreadIn(f) > 0) ...[
                                        const SizedBox(width: 6),
                                        _CountBadge(count: unreadIn(f)),
                                      ],
                                    ],
                                  ),
                                ),
                                if (i == 0)
                                  Tab(
                                    height: 38,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text('Сотрудники'),
                                        if (state.colleagues.isNotEmpty) ...[
                                          const SizedBox(width: 6),
                                          _CountBadge(
                                            count: state.colleagues.length,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                        Expanded(
                          child: TabBarView(
                            children: [
                              for (final (i, f) in folders.indexed) ...[
                                list(f),
                                if (i == 0) people(),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListMessage extends StatelessWidget {
  const _ListMessage({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Center(
      child: SingleChildScrollView(
        child: AppEmptyState(icon: icon, title: title),
      ),
    ),
  );
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 20,
      constraints: const BoxConstraints(minWidth: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: scheme.onSurfaceVariant.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          count > 999 ? '999+' : '$count',
          style: TextStyle(
            color: scheme.surface,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({
    super.key,
    required this.chat,
    required this.compact,
    required this.lastSenderName,
    required this.selected,
    required this.onTap,
    required this.onMenu,
  });

  final Chat chat;

  final bool compact;
  final String? lastSenderName;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<Offset> onMenu;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = ChatColors.of(context);
    final last = chat.last;
    final hasUnread = chat.unread > 0;

    final fg = selected ? colors.onSelection : scheme.onSurface;
    final fg2 = selected
        ? colors.onSelection.withValues(alpha: 0.78)
        : scheme.onSurfaceVariant;
    final accent = selected ? colors.onSelection : scheme.primary;

    final typeIcon = switch (chat.type) {
      ChatType.group => Icons.group_outlined,
      ChatType.channel => Icons.campaign_outlined,
      _ => null,
    };

    final Widget preview;
    if (chat.typingName != null) {
      preview = Text(
        chat.type == ChatType.direct
            ? 'печатает…'
            : '${chat.typingName} печатает…',
        key: const ValueKey('typing'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: accent, fontSize: 14),
      );
    } else if (last == null) {
      preview = Text(
        switch (chat.type) {
          ChatType.group => 'Группа создана',
          ChatType.channel => 'Канал создан',
          _ => 'Нет сообщений',
        },
        key: const ValueKey('empty'),
        maxLines: 1,
        style: TextStyle(color: fg2, fontSize: 14),
      );
    } else {
      String? prefix;
      if (last.isMine && chat.type != ChatType.saved) {
        prefix = 'Вы: ';
      } else if (chat.type == ChatType.group && lastSenderName != null) {
        prefix = '$lastSenderName: ';
      }
      preview = Text.rich(
        TextSpan(
          children: [
            if (prefix != null)
              TextSpan(
                text: prefix,
                style: TextStyle(color: accent),
              ),
            TextSpan(text: last.preview.replaceAll('\n', ' ')),
          ],
        ),
        key: ValueKey(last.id),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: fg2, fontSize: 14),
      );
    }

    final Widget trailing;
    if (hasUnread) {
      trailing = Container(
        key: ValueKey('unread-${chat.unread}'),
        height: 22,
        constraints: const BoxConstraints(minWidth: 22),
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          color: selected
              ? colors.onSelection
              : (chat.muted ? scheme.onSurfaceVariant : scheme.primary),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            chat.unread > 99 ? '99+' : '${chat.unread}',
            style: TextStyle(
              color: selected ? colors.selection : scheme.onPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
        ),
      );
    } else if (chat.pinned) {
      trailing = AppIcon(
        Icons.push_pin_outlined,
        key: const ValueKey('pin'),
        size: 18,
        color: fg2,
      );
    } else {
      trailing = const SizedBox(key: ValueKey('none'), height: 22);
    }

    return AnimatedContainer(
      duration: Motion.fast,
      color: selected ? colors.selection : Colors.transparent,
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          onSecondaryTapUp: (d) => onMenu(d.globalPosition),
          onLongPressStart: Adaptive.isDesktop
              ? null
              : (d) => onMenu(d.globalPosition),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: compact ? 6 : 9,
              ),
              child: Row(
                children: [
                  Avatar.chat(chat, size: compact ? 46 : 56),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (typeIcon != null) ...[
                              AppIcon(typeIcon, size: 18, color: fg),
                              const SizedBox(width: 4),
                            ],
                            Flexible(
                              child: Text(
                                chat.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: fg,
                                ),
                              ),
                            ),
                            if (chat.room?.encrypted ?? false) ...[
                              const SizedBox(width: 4),
                              Semantics(
                                label: 'Зашифрован',
                                child: AppIcon(
                                  Icons.lock_outline_rounded,
                                  size: 14,
                                  color: fg2,
                                ),
                              ),
                            ],
                            if (chat.muted) ...[
                              const SizedBox(width: 4),
                              AppIcon(
                                Icons.volume_off_outlined,
                                size: 15,
                                color: fg2,
                              ),
                            ],
                            const Spacer(),
                            const SizedBox(width: 8),
                            if (last != null && last.isMine) ...[
                              AppIcon(
                                switch (last.status) {
                                  MessageStatus.sending => Icons.schedule,
                                  MessageStatus.sent => Icons.done,
                                  MessageStatus.read => Icons.done_all,
                                },
                                size: 17,
                                color: accent,
                              ),
                              const SizedBox(width: 4),
                            ],
                            if (last != null)
                              Text(
                                formatListTime(last.time),
                                style: TextStyle(fontSize: 13, color: fg2),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: AnimatedSwitcher(
                                duration: Motion.fast,
                                layoutBuilder: (current, previous) => Stack(
                                  alignment: Alignment.centerLeft,
                                  children: [
                                    ...previous,
                                    if (current != null) current,
                                  ],
                                ),
                                child: preview,
                              ),
                            ),
                            const SizedBox(width: 8),
                            AnimatedSwitcher(
                              duration: Motion.medium,
                              switchInCurve: Curves.easeOutBack,
                              switchOutCurve: Motion.exit,
                              transitionBuilder: (child, animation) =>
                                  ScaleTransition(
                                    scale: animation,
                                    child: FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    ),
                                  ),
                              child: trailing,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ColleagueTile extends StatelessWidget {
  const _ColleagueTile({super.key, required this.user, required this.onTap});

  final AppUser user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Avatar.user(user, size: 48, showOnline: false),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (user.role.isNotEmpty)
                    Text(
                      user.role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  if (user.email.isNotEmpty)
                    Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted.copyWith(fontSize: 12.5),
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
