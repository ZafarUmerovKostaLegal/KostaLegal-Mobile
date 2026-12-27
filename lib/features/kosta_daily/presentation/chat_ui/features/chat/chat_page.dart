import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../../core/widgets/liquid_glass.dart';
import '../../../../../../core/platform/app_platform.dart';
import '../../../../../../core/widgets/adaptive_controls.dart';
import '../../../../../../core/widgets/app_icon.dart';
import '../../../../domain/entities/chat_entities.dart';
import '../../../../domain/repositories/chat_repository.dart';
import '../../core/adaptive.dart';
import '../../core/files/file_service.dart';
import '../../core/format.dart';
import '../../core/motion.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../state/chats_cubit.dart';
import '../../state/settings_cubit.dart';
import '../../widgets/actions_menu.dart';
import '../../widgets/adaptive_panel.dart';
import '../../widgets/avatar.dart';
import 'chat_info_panel.dart';
import 'composer.dart';
import 'message_bubble.dart';
import 'pinned_bar.dart';
import 'swipe_to_reply.dart';
import 'typing_indicator.dart';

const _quickReactions = kostaDailyReactionEmojis;

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.chatId});

  final String chatId;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late final ChatsCubit _cubit;
  final ScrollController _scroll = ScrollController();

  final ValueNotifier<bool> _showJumpDown = ValueNotifier(false);

  final Set<String> _seen = {};
  String? _replyToId;

  bool _primed = false;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<ChatsCubit>();
    _cubit.enterChat(widget.chatId, this);
    final chat = _cubit.state.chatById(widget.chatId);
    if (chat != null) _seen.addAll(chat.messages.map((m) => m.id));
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _cubit.markRead(widget.chatId);
    });
  }

  @override
  void dispose() {
    _cubit.leaveChat(this);
    _scroll.dispose();
    _showJumpDown.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    _showJumpDown.value = _scroll.offset > 400;
    final pos = _scroll.position;
    if (pos.maxScrollExtent > 0 && pos.pixels >= pos.maxScrollExtent - 96) {
      _cubit.loadOlder();
    }
  }

  void _prefetchIfShort() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (_scroll.position.maxScrollExtent <= 48) _cubit.loadOlder();
    });
  }

  void _jumpDown() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(0, duration: Motion.slow, curve: Motion.emphasized);
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Message? _replyOf(Chat chat, Message m) =>
      chat.messageById(m.replyToId) ?? m.quote;

  String _authorName(ChatsState state, Message m) =>
      m.isMine ? 'Вы' : (state.user(m.senderId)?.name ?? '');

  void _send(String text) {
    _cubit.sendText(widget.chatId, text, replyToId: _replyToId);
    setState(() => _replyToId = null);
    _jumpDown();
  }

  Future<void> _pick({required bool images}) async {
    final files = images
        ? await FileService.pickImages()
        : await FileService.pickFiles();
    if (!mounted || files.isEmpty) return;
    for (final f in files) {
      _cubit.sendFile(
        widget.chatId,
        path: f.path,
        name: f.name,
        size: f.size,
        isImage: f.isImage,
        replyToId: _replyToId,
      );
    }
    setState(() => _replyToId = null);
    _jumpDown();
  }

  Future<void> _openFile(Message message) async {
    if (message.attachments.isNotEmpty) {
      final repository = context.read<ChatRepository>();
      for (final a in message.attachments) {
        try {
          final bytes = await repository.getAttachmentFile(a.id);
          await FileService.save(a.fileName, bytes);
        } catch (_) {
          if (mounted) _toast('Не удалось загрузить «${a.fileName}»');
        }
      }
      return;
    }
    final path = message.filePath;
    if (path == null) {
      _toast('Файл недоступен');
      return;
    }
    final opened = await FileService.open(path);
    if (!opened && mounted) _toast('Не удалось открыть файл');
  }

  Future<void> _showChatActions(Chat chat, BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject()! as RenderBox;
    final position = box.localToGlobal(box.size.bottomRight(Offset.zero));
    final router = GoRouter.of(context);
    final result = await showActionsMenu(
      context,
      position: position,
      actions: [
        const MenuAction('info', 'Сведения', Icons.info_outline_rounded),
        MenuAction(
          'mute',
          chat.muted ? 'Включить уведомления' : 'Без звука',
          chat.muted
              ? Icons.notifications_outlined
              : Icons.notifications_off_outlined,
        ),
        if (chat.room?.isCompanyChannel != true)
          MenuAction(
            'pin',
            chat.pinned ? 'Открепить' : 'Закрепить',
            Icons.push_pin_outlined,
          ),
        if (chat.type != ChatType.saved && chat.room?.isCompanyChannel != true)
          const MenuAction(
            'delete',
            'Удалить чат',
            Icons.delete_outline,
            destructive: true,
          ),
      ],
    );
    if (!mounted || result == null) return;
    switch (result) {
      case 'info':
        await showChatInfo(context, chat.id);
      case 'mute':
        _cubit.toggleMute(chat.id);
      case 'pin':
        _cubit.togglePin(chat.id);
      case 'delete':
        final ok = await confirmAction(
          context,
          title: 'Удалить чат?',
          message: '«${chat.title}» исчезнет из списка вместе с перепиской.',
          confirmLabel: 'Удалить',
        );
        if (!ok) return;
        router.go(Routes.chats);
        _cubit.deleteChat(chat.id);
    }
  }

  Future<void> _showMessageMenu(Message message, Offset position) async {
    if (message.deleted) return;
    if (!Adaptive.isDesktop) HapticFeedback.mediumImpact();
    final hasFile =
        message.kind == MessageKind.file || message.kind == MessageKind.image;
    final pins = _cubit.state.pins;
    final pinned = pins.items.any((p) => p.messageId.toString() == message.id);
    final result = await showActionsMenu(
      context,
      position: position,
      reactions: _quickReactions,
      actions: [
        const MenuAction('reply', 'Ответить', Icons.reply),
        if (message.text.isNotEmpty)
          const MenuAction('copy', 'Копировать', Icons.copy),
        if (hasFile)
          const MenuAction('open', 'Сохранить файл', Icons.download_rounded),
        if (message.isMine && message.text.isNotEmpty)
          const MenuAction('edit', 'Изменить', Icons.edit_outlined),
        if (pins.canPin)
          MenuAction(
            pinned ? 'unpin' : 'pin',
            pinned ? 'Открепить' : 'Закрепить',
            Icons.push_pin_outlined,
          ),
        if (message.isMine)
          const MenuAction(
            'delete',
            'Удалить',
            Icons.delete_outline,
            destructive: true,
          ),
      ],
    );
    if (!mounted || result == null) return;

    if (result.startsWith(kReactionPrefix)) {
      _cubit.toggleReaction(
        widget.chatId,
        message.id,
        result.substring(kReactionPrefix.length),
      );
      return;
    }
    switch (result) {
      case 'reply':
        setState(() => _replyToId = message.id);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: message.text));
        if (mounted) _toast('Скопировано');
      case 'open':
        await _openFile(message);
      case 'edit':
        final text = await showTextPrompt(
          context,
          title: 'Изменить сообщение',
          initial: message.text,
          maxLines: 6,
        );
        if (text != null) _cubit.editMessage(widget.chatId, message.id, text);
      case 'pin':
        _cubit.pinMessage(widget.chatId, message.id);
      case 'unpin':
        _cubit.unpinMessage(widget.chatId, message.id);
      case 'delete':
        if (_replyToId == message.id) setState(() => _replyToId = null);
        _cubit.deleteMessage(widget.chatId, message.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (wideChat, textScale, enterToSend, animations) = context
        .select<SettingsCubit, (bool, double, bool, bool)>(
          (c) => (
            c.state.wideChat,
            c.state.textScale,
            c.state.enterToSend,
            c.state.animations,
          ),
        );
    final maxWidth = wideChat ? double.infinity : Adaptive.maxContentWidth;

    return Listener(
      onPointerDown: (e) {
        if (e.kind == PointerDeviceKind.mouse) {
          final int btns = e.buttons;
          if ((btns & kBackMouseButton) != 0) {
            context.go(Routes.chats);
          }
        }
      },
      child: BlocBuilder<ChatsCubit, ChatsState>(
        buildWhen: (a, b) =>
            !identical(a.chatById(widget.chatId), b.chatById(widget.chatId)) ||
            a.loadingMessages != b.loadingMessages ||
            a.loadingOlder != b.loadingOlder ||
            a.pins != b.pins ||
            a.users.length != b.users.length,
        builder: (context, state) {
          final chat = state.chatById(widget.chatId);
          if (chat == null) return const _ChatNotFound();

          final colors = ChatColors.of(context);
          final replyMessage = chat.messageById(_replyToId);
          final loading =
              state.loadingMessages && state.activeChatId == widget.chatId;
          if (!_primed && !loading && state.activeChatId == widget.chatId) {
            _primed = true;
            _seen.addAll(chat.messages.map((m) => m.id));
            _prefetchIfShort();
          }

          final glass = AppPlatform.isCupertino;
          final footer = !chat.canPost
              ? _ChannelFooter(
                  muted: chat.muted,
                  onToggle: () => _cubit.toggleMute(chat.id),
                )
              : Composer(
                  maxWidth: maxWidth,
                  enterToSend: enterToSend,
                  onSend: _send,
                  onPickImages: () => _pick(images: true),
                  onPickFiles: () => _pick(images: false),
                  onSticker: (sticker) {
                    _cubit.sendSticker(widget.chatId, sticker);
                    _jumpDown();
                  },
                  onVoice: () =>
                      _toast('Запись голосовых появится вместе с логикой'),
                  replyTo: replyMessage,
                  replyAuthor: replyMessage == null
                      ? null
                      : _authorName(state, replyMessage),
                  onCancelReply: () => setState(() => _replyToId = null),
                );

          return Scaffold(
            backgroundColor: colors.background,
            resizeToAvoidBottomInset: !glass,
            extendBody: glass,
            bottomNavigationBar: glass
                ? Builder(
                    builder: (context) => Padding(
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.viewInsetsOf(context).bottom,
                      ),
                      child: footer,
                    ),
                  )
                : null,
            appBar: _buildAppBar(context, chat),
            body: Column(
              children: [
                PinnedBar(
                  pins: state.pins,
                  labelFor: (id) => state.user(id.toString())?.name ?? 'Вы',
                  onUnpin: (id) =>
                      _cubit.unpinMessage(widget.chatId, id.toString()),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      if (loading)
                        const Center(child: AppSpinner())
                      else
                        _buildMessages(
                          state,
                          chat,
                          maxWidth: maxWidth,
                          textScale: textScale,
                          animations: animations,
                        ),
                      Builder(
                        builder: (context) => Positioned(
                          right: 14,
                          bottom: glass
                              ? 14 + MediaQuery.paddingOf(context).bottom
                              : 14,
                          child: ValueListenableBuilder<bool>(
                            valueListenable: _showJumpDown,
                            builder: (context, show, child) => AnimatedScale(
                              scale: show ? 1 : 0,
                              duration: Motion.medium,
                              curve: show ? Curves.easeOutBack : Motion.exit,
                              child: child,
                            ),
                            child: AppFab.small(
                              heroTag: null,
                              tooltip: 'К последним сообщениям',
                              elevation: 2,
                              onPressed: _jumpDown,
                              child: const AppIcon(
                                Icons.keyboard_arrow_down_rounded,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!glass) footer,
              ],
            ),
          );
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context, Chat chat) {
    final scheme = Theme.of(context).colorScheme;
    final wide = Adaptive.isWide(context);
    final typing = chat.typingName != null;
    final subtitle = typing
        ? (chat.type == ChatType.direct
              ? 'печатает…'
              : '${chat.typingName} печатает…')
        : chat.statusLine;
    final compact = MediaQuery.sizeOf(context).width < 400;
    void openInfo() => showChatInfo(context, chat.id);

    return AppBar(
      automaticallyImplyLeading: !wide,
      titleSpacing: wide ? 10 : 0,
      shape: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      title: InkWell(
        onTap: openInfo,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              Avatar.chat(chat, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      chat.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: Motion.fast,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, if (current != null) current],
                      ),
                      child: Text(
                        subtitle,
                        key: ValueKey(subtitle),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w400,
                          color: typing
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (chat.type == ChatType.direct && !compact)
          IconButton(
            tooltip: 'Аудиозвонок',
            icon: const AppIcon(Icons.call_outlined, size: 24),
            onPressed: () => _toast('Звонки появятся позже'),
          ),
        if (!compact)
          IconButton(
            tooltip: 'Поиск по чату',
            icon: const AppIcon(Icons.search, size: 24),
            onPressed: () => _toast('Поиск по чату появится вместе с логикой'),
          ),
        Builder(
          builder: (buttonContext) => IconButton(
            tooltip: 'Действия',
            icon: const AppIcon(Icons.more_vert_rounded, size: 24),
            onPressed: () => _showChatActions(chat, buttonContext),
          ),
        ),
        const SizedBox(width: 6),
      ],
    );
  }

  Widget _buildMessages(
    ChatsState state,
    Chat chat, {
    required double maxWidth,
    required double textScale,
    required bool animations,
  }) {
    final messages = chat.messages;
    final typing = chat.typingName != null;
    if (messages.isEmpty && !typing) return _EmptyChat(chat: chat);

    return LayoutBuilder(
      builder: (context, constraints) {
        final paneWidth = constraints.maxWidth > maxWidth
            ? maxWidth
            : constraints.maxWidth;
        final showAvatars =
            chat.type == ChatType.group ||
            (chat.type == ChatType.channel && chat.room?.canPost == true);
        final bubbleMax = ((paneWidth - 28 - (showAvatars ? 44 : 0)) * 0.72)
            .clamp(180.0, 760.0)
            .toDouble();
        final extra = typing ? 1 : 0;
        final older = state.loadingOlder ? 1 : 0;

        Widget framed({required Key key, required Widget child}) {
          if (maxWidth == double.infinity) {
            return KeyedSubtree(key: key, child: child);
          }
          return Center(
            key: key,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: child,
            ),
          );
        }

        return ListView.builder(
          controller: _scroll,
          reverse: true,
          padding: EdgeInsets.fromLTRB(
            0,
            12,
            0,
            AppPlatform.isCupertino
                ? 12 + MediaQuery.paddingOf(context).bottom
                : 12,
          ),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: messages.length + extra + older,
          itemBuilder: (context, i) {
            if (older == 1 && i == messages.length + extra) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: AppSpinner(strokeWidth: 2),
                  ),
                ),
              );
            }
            if (typing && i == 0) {
              return framed(
                key: const ValueKey('typing'),
                child: Appear(
                  animate: animations,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                    child: Row(
                      children: [
                        if (showAvatars) const SizedBox(width: 44),
                        const TypingBubble(),
                      ],
                    ),
                  ),
                ),
              );
            }

            final index = messages.length - 1 - (i - extra);
            final m = messages[index];
            final prev = index > 0 ? messages[index - 1] : null;
            final next = index < messages.length - 1
                ? messages[index + 1]
                : null;

            final newDay = prev == null || !isSameDay(prev.time, m.time);
            final first =
                prev == null ||
                prev.senderId != m.senderId ||
                !isSameDay(prev.time, m.time);
            final last =
                next == null ||
                next.senderId != m.senderId ||
                !isSameDay(next.time, m.time);

            final sender = state.user(m.senderId);
            final reply = _replyOf(chat, m);

            final bubble = GestureDetector(
              onSecondaryTapUp: (d) => _showMessageMenu(m, d.globalPosition),
              onLongPressStart: Adaptive.isDesktop
                  ? null
                  : (d) => _showMessageMenu(m, d.globalPosition),
              child: MessageBubble(
                message: m,
                maxWidth: bubbleMax,
                textScale: textScale,
                isLastInGroup: last,
                sender: showAvatars && !m.isMine && first ? sender : null,
                reply: reply,
                replyAuthor: reply == null ? '' : _authorName(state, reply),
                onOpenFile: () => _openFile(m),
                onToggleReaction: (emoji) {
                  HapticFeedback.selectionClick();
                  _cubit.toggleReaction(widget.chatId, m.id, emoji);
                },
              ),
            );

            Widget row = Padding(
              padding: EdgeInsets.fromLTRB(14, first ? 8 : 2, 14, 0),
              child: Row(
                mainAxisAlignment: m.isMine
                    ? MainAxisAlignment.end
                    : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (showAvatars && !m.isMine) ...[
                    if (last && sender != null)
                      Avatar.user(sender, size: 36, showOnline: false)
                    else
                      const SizedBox(width: 36),
                    const SizedBox(width: 8),
                  ],
                  Flexible(child: bubble),
                ],
              ),
            );

            if (!Adaptive.isDesktop) {
              row = SwipeToReply(
                onReply: () => setState(() => _replyToId = m.id),
                child: row,
              );
            }

            final isNew = _seen.add(m.id) && index == messages.length - 1;
            return framed(
              key: ValueKey(m.id),
              child: Appear(
                animate: isNew && animations,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (newDay) _DaySeparator(label: formatDayLabel(m.time)),
                    row,
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.chat});

  final Chat chat;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hint = switch (chat.type) {
      ChatType.direct => 'Напишите первое сообщение',
      ChatType.group => 'Группа создана. Напишите первое сообщение',
      ChatType.channel =>
        chat.canPost
            ? 'Канал создан. Опубликуйте первую запись'
            : 'В канале пока нет записей',
      ChatType.saved => 'Сохраняйте здесь заметки и файлы',
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Avatar.chat(chat, size: 88, showOnline: false),
            const SizedBox(height: 14),
            Text(
              chat.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              hint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      child: Row(
        children: [
          const Expanded(child: Divider(height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              label,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
          const Expanded(child: Divider(height: 1)),
        ],
      ),
    );
  }
}

class _ChannelFooter extends StatelessWidget {
  const _ChannelFooter({required this.muted, required this.onToggle});

  final bool muted;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (AppPlatform.isCupertino) {
      return SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: LiquidGlass(
          height: 50,
          child: TextButton(
            onPressed: onToggle,
            child: Text(
              muted ? 'Включить уведомления' : 'Отключить уведомления',
            ),
          ),
        ),
      );
    }
    return Material(
      color: scheme.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 52,
            width: double.infinity,
            child: TextButton(
              onPressed: onToggle,
              child: Text(
                muted ? 'Включить уведомления' : 'Отключить уведомления',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatNotFound extends StatelessWidget {
  const _ChatNotFound();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ChatColors.of(context).background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Чат не найден или удалён'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.go(Routes.chats),
              child: const Text('К списку чатов'),
            ),
          ],
        ),
      ),
    );
  }
}
