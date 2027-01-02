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
import '../../../../../../core/widgets/app_controls.dart';
import '../../../../domain/chat_ui_helpers.dart';
import '../../../../domain/entities/chat_entities.dart';
import '../../../../domain/repositories/chat_repository.dart';
import '../../../encryption/encryption_cubit.dart';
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
import '../../widgets/mute_sheet.dart';
import '../encryption/encryption_banner.dart';
import '../encryption/encryption_panel.dart';
import 'board_composer.dart';
import 'chat_info_panel.dart';
import 'composer.dart';
import 'message_bubble.dart';
import 'message_scroller.dart';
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
  late final _scroller = MessageScroller(_scroll);
  final _searchField = TextEditingController();
  String? _replyToId;
  String? _flashId;
  bool _searching = false;
  List<String> _matches = const [];
  int _match = 0;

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
    _searchField.dispose();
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

  Future<bool> _send(String text) {
    final sent = _cubit.sendText(widget.chatId, text, replyToId: _replyToId);
    setState(() => _replyToId = null);
    _jumpDown();
    return sent;
  }

  void _sendMedia(Future<bool> Function(String? replyToId) send) {
    send(_replyToId).ignore();
    setState(() => _replyToId = null);
    _jumpDown();
  }

  Future<bool> _pick(String caption, {required bool images}) async {
    final files = images
        ? await FileService.pickImages()
        : await FileService.pickFiles();
    if (!mounted || files.isEmpty) return false;
    final sent = _cubit.sendFiles(
      widget.chatId,
      [for (final f in files) (path: f.path, name: f.name)],
      caption: caption,
      replyToId: _replyToId,
    );
    setState(() => _replyToId = null);
    _jumpDown();
    return sent;
  }

  Future<void> _createPoll() => showPollComposer(context, (poll) async {
    final problem = await _cubit.createPoll(
      widget.chatId,
      poll,
      replyToId: _replyToId,
    );
    if (problem == null && mounted) {
      setState(() => _replyToId = null);
      _jumpDown();
    }
    return problem;
  });

  Future<void> _createChecklist() =>
      showChecklistComposer(context, (checklist) async {
        final problem = await _cubit.createChecklist(widget.chatId, checklist);
        if (problem == null && mounted) _jumpDown();
        return problem;
      });

  List<String> get _order => [
    for (final m in _cubit.state.chatById(widget.chatId)?.messages ?? const [])
      m.id,
  ];

  Future<void> _openMessage(String id) async {
    if (!_order.contains(id) && !await _cubit.reveal(id)) {
      if (mounted) _toast('Сообщение не найдено');
      return;
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(() => _flashId = id);
    await _scroller.scrollTo(id, _order);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (mounted && _flashId == id) setState(() => _flashId = null);
  }

  void _search(String query) {
    final matches = _cubit.search(widget.chatId, query);
    setState(() {
      _matches = matches;
      _match = matches.length - 1;
    });
    _showMatch();
  }

  void _moveMatch(int step) {
    if (_matches.isEmpty) return;
    setState(() => _match = (_match + step) % _matches.length);
    _showMatch();
  }

  void _showMatch() {
    if (_matches.isEmpty) return;
    _scroller.scrollTo(_matches[_match], _order).ignore();
  }

  void _closeSearch() {
    _searchField.clear();
    setState(() {
      _searching = false;
      _matches = const [];
    });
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
      title: chat.title,
      actions: [
        const MenuAction('search', 'Поиск по чату', Icons.search),
        if (canShowEncryption(context, chat))
          MenuAction(
            'encryption',
            context.read<EncryptionCubit>().state!.title,
            Icons.lock_outline_rounded,
          ),
        const MenuAction('info', 'Сведения', Icons.info_outline_rounded),
        MenuAction(
          'mute',
          'Уведомления',
          chat.muted
              ? Icons.notifications_off_outlined
              : Icons.notifications_outlined,
        ),
        if (chat.room?.isCompanyChannel != true)
          MenuAction(
            'pin',
            chat.pinned ? 'Открепить' : 'Закрепить',
            Icons.push_pin_outlined,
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
    if (!mounted || result == null) return;
    switch (result) {
      case 'info':
        await showChatInfo(context, chat.id);
      case 'search':
        setState(() => _searching = true);
      case 'encryption':
        await showEncryptionPanel(context, chat: chat);
      case 'mute':
        await showMuteOptions(context, chat);
      case 'pin':
        _cubit.togglePin(chat.id);
      case 'delete':
        final ok = await confirmDeleteGroup(context, chat);
        if (!ok) return;
        router.go(Routes.chats);
        _cubit.deleteChat(chat.id);
    }
  }

  bool _canEdit(Message message) {
    if (!message.isMine || message.text.isEmpty) return false;
    final sealed = message.source?.cipher != null;
    final inEncryptedRoom =
        _cubit.state.chatById(widget.chatId)?.room?.encrypted ?? false;
    return switch (message.kind) {
      MessageKind.text => true,
      MessageKind.image || MessageKind.file => !sealed && !inEncryptedRoom,
      _ => false,
    };
  }

  Future<void> _showMessageMenu(Message message, Offset position) async {
    if (message.deleted) return;
    if (!Adaptive.isDesktop) HapticFeedback.mediumImpact();
    final hasFile =
        message.kind == MessageKind.file || message.kind == MessageKind.image;
    final pins = _cubit.state.pins;
    final room = _cubit.state.chatById(widget.chatId)?.room;
    final pinned = pins.items.any((p) => p.messageId.toString() == message.id);
    final result = await showActionsMenu(
      context,
      position: position,
      reactions: _quickReactions,
      actions: [
        const MenuAction('reply', 'Ответить', Icons.reply),
        if (message.text.isNotEmpty && message.kind != MessageKind.sticker)
          const MenuAction('copy', 'Копировать', Icons.copy),
        if (hasFile)
          const MenuAction('open', 'Сохранить файл', Icons.download_rounded),
        if (_canEdit(message))
          const MenuAction('edit', 'Изменить', Icons.edit_outlined),
        if (pins.canPin)
          MenuAction(
            pinned ? 'unpin' : 'pin',
            pinned ? 'Открепить' : 'Закрепить',
            Icons.push_pin_outlined,
          ),
        if (message.isMine || room?.myRole == 'admin')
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
        final ok = await confirmAction(
          context,
          title: 'Удалить сообщение?',
          message: 'Сообщение будет удалено для всех участников чата.',
          confirmLabel: 'Удалить',
        );
        if (!ok || !mounted) return;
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
                  onToggle: () => showMuteOptions(context, chat),
                )
              : Composer(
                  maxWidth: maxWidth,
                  enterToSend: enterToSend,
                  onSend: _send,
                  onPickImages: (caption) => _pick(caption, images: true),
                  onPickFiles: (caption) => _pick(caption, images: false),
                  onSticker: (sticker) {
                    context.read<SettingsCubit>().rememberSticker(sticker);
                    _sendMedia(
                      (replyToId) => _cubit.sendSticker(
                        widget.chatId,
                        sticker,
                        replyToId: replyToId,
                      ),
                    );
                  },
                  onGif: (url) => _sendMedia(
                    (replyToId) => _cubit.sendGif(
                      widget.chatId,
                      url,
                      replyToId: replyToId,
                    ),
                  ),
                  recentStickers: context
                      .read<SettingsCubit>()
                      .state
                      .recentStickers,
                  onPoll: _createPoll,
                  onChecklist: chat.room?.canHaveChecklists ?? false
                      ? _createChecklist
                      : null,
                  replyTo: replyMessage,
                  replyAuthor: replyMessage == null
                      ? null
                      : _authorName(state, replyMessage),
                  onCancelReply: () => setState(() => _replyToId = null),
                );

          return Scaffold(
            backgroundColor: glass
                ? colors.background
                : Theme.of(context).colorScheme.surface,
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
            appBar: _searching
                ? _buildSearchBar(context)
                : _buildAppBar(context, chat),
            body: Column(
              children: [
                PinnedBar(
                  pins: state.pins,
                  labelFor: (id) => state.user(id.toString())?.name ?? 'Вы',
                  onUnpin: (id) =>
                      _cubit.unpinMessage(widget.chatId, id.toString()),
                  onOpen: (id) => _openMessage(id.toString()),
                ),
                Expanded(
                  child: Material(
                    color: colors.background,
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
        : [
            chat.statusLine,
            if (chat.room?.encrypted ?? false) 'зашифрован',
            if (chat.muted)
              'без уведомлений ${muteLabel(chat.room?.mutedUntil)}',
          ].join(' · ');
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
        if (!compact)
          IconButton(
            tooltip: 'Поиск по чату',
            icon: const AppIcon(Icons.search, size: 24),
            onPressed: () => setState(() => _searching = true),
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

  PreferredSizeWidget _buildSearchBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final empty = _searchField.text.trim().isEmpty;
    return AppBar(
      titleSpacing: 0,
      shape: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      leading: IconButton(
        tooltip: 'Закрыть поиск',
        icon: const AppIcon(Icons.arrow_back_rounded, size: 24),
        onPressed: _closeSearch,
      ),
      title: AppSearchField(
        controller: _searchField,
        hint: 'Поиск по сообщениям',
        dense: true,
        autofocus: true,
        onChanged: _search,
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Text(
            empty
                ? ''
                : _matches.isEmpty
                ? 'Нет'
                : '${_matches.length - _match} из ${_matches.length}',
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        ),
        IconButton(
          tooltip: 'Предыдущее совпадение',
          visualDensity: VisualDensity.compact,
          icon: const AppIcon(Icons.keyboard_arrow_up_rounded),
          onPressed: _matches.length < 2 ? null : () => _moveMatch(-1),
        ),
        IconButton(
          tooltip: 'Следующее совпадение',
          visualDensity: VisualDensity.compact,
          icon: const AppIcon(Icons.keyboard_arrow_down_rounded),
          onPressed: _matches.length < 2 ? null : () => _moveMatch(1),
        ),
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
                query: _searching ? _searchField.text : '',
                highlighted:
                    _flashId == m.id ||
                    (_searching &&
                        _matches.isNotEmpty &&
                        _matches[_match] == m.id),
                onOpenReply: m.replyToId == null
                    ? null
                    : () => _openMessage(m.replyToId!),
                board: BoardActions(
                  canClosePoll: m.isMine || chat.room?.myRole == 'admin',
                  onVote: _cubit.votePoll,
                  onClosePoll: _cubit.closePoll,
                  onToggleTask: _cubit.toggleTask,
                  onAddTask: _cubit.addTask,
                  onRemoveTask: _cubit.removeTask,
                ),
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
              key: _scroller.keyOf(m.id),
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
