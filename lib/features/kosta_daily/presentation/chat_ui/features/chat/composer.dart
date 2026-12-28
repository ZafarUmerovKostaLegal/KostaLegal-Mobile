import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../../core/widgets/press_scale.dart';
import '../../../../../../core/widgets/liquid_glass.dart';
import '../../../../../../core/platform/app_platform.dart';
import '../../../../../../core/widgets/app_icon.dart';
import '../../core/adaptive.dart';
import '../../core/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import '../../widgets/actions_menu.dart';
import 'emoji_panel.dart';

class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.onSend,
    required this.onPickImages,
    required this.onPickFiles,
    required this.onSticker,
    required this.onGif,
    required this.onPoll,
    this.onChecklist,
    this.recentStickers = const [],
    this.replyTo,
    this.replyAuthor,
    this.onCancelReply,
    this.enterToSend = true,
    this.maxWidth = double.infinity,
  });

  final Future<bool> Function(String text) onSend;
  final Future<bool> Function(String caption) onPickImages;
  final Future<bool> Function(String caption) onPickFiles;
  final ValueChanged<String> onSticker;
  final ValueChanged<String> onGif;
  final VoidCallback onPoll;
  final VoidCallback? onChecklist;
  final List<String> recentStickers;
  final Message? replyTo;
  final String? replyAuthor;
  final VoidCallback? onCancelReply;
  final bool enterToSend;
  final double maxWidth;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  final TextEditingController _controller = TextEditingController();
  late final FocusNode _focus = FocusNode(onKeyEvent: _onKey);
  bool _hasText = false;
  bool _panelOpen = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final hasText = _controller.text.trim().isNotEmpty;
      if (hasText != _hasText) setState(() => _hasText = hasText);
    });
    _focus.addListener(() {
      if (!Adaptive.isDesktop && _focus.hasFocus && _panelOpen) {
        setState(() => _panelOpen = false);
      }
    });
  }

  @override
  void didUpdateWidget(Composer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.replyTo != null && widget.replyTo?.id != oldWidget.replyTo?.id) {
      _focus.requestFocus();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!Adaptive.isDesktop || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape && _panelOpen) {
      setState(() => _panelOpen = false);
      return KeyEventResult.handled;
    }
    final isEnter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (!isEnter || !widget.enterToSend) return KeyEventResult.ignored;
    if (HardwareKeyboard.instance.isShiftPressed) return KeyEventResult.ignored;
    if (_controller.value.composing.isValid) return KeyEventResult.ignored;
    _send();
    return KeyEventResult.handled;
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    if (Adaptive.isDesktop) _focus.requestFocus();
    final sent = await widget.onSend(text);
    if (sent || !mounted || _controller.text.isNotEmpty) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Future<void> _sendFiles(Future<bool> Function(String caption) pick) async {
    final caption = _controller.text;
    final sent = await pick(caption.trim());
    if (sent && mounted && _controller.text == caption) _controller.clear();
  }

  void _insert(String emoji) {
    final value = _controller.value;
    final sel = value.selection;
    final start = sel.isValid ? sel.start : value.text.length;
    final end = sel.isValid ? sel.end : value.text.length;
    _controller.value = TextEditingValue(
      text: value.text.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
    );
  }

  void _togglePanel() {
    final open = !_panelOpen;
    if (open && !Adaptive.isDesktop) _focus.unfocus();
    setState(() => _panelOpen = open);
  }

  Future<void> _attach(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject()! as RenderBox;
    final position = box.localToGlobal(const Offset(0, -96));
    final result = await showActionsMenu(
      context,
      position: position,
      title: 'Прикрепить',
      actions: [
        const MenuAction('image', 'Фото или изображение', Icons.image_outlined),
        const MenuAction('file', 'Файл', Icons.description_outlined),
        const MenuAction('poll', 'Опрос или викторина', Icons.poll_outlined),
        if (widget.onChecklist != null)
          const MenuAction('checklist', 'Чеклист', Icons.checklist_rounded),
      ],
    );
    if (!mounted) return;
    switch (result) {
      case 'image':
        await _sendFiles(widget.onPickImages);
      case 'file':
        await _sendFiles(widget.onPickFiles);
      case 'poll':
        widget.onPoll();
      case 'checklist':
        widget.onChecklist?.call();
    }
  }

  Widget _glass(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reply = widget.replyTo;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.maxWidth),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 8,
                  children: [
                    Builder(
                      builder: (buttonContext) => LiquidGlass(
                        width: 46,
                        height: 46,
                        child: IconButton(
                          tooltip: 'Прикрепить',
                          icon: const AppIcon(Icons.add_rounded, size: 24),
                          color: scheme.onSurface,
                          onPressed: () => _attach(buttonContext),
                        ),
                      ),
                    ),
                    Expanded(
                      child: LiquidGlass(
                        radius: 23,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (reply != null)
                              _ReplyBar(
                                author: widget.replyAuthor ?? '',
                                text: reply.preview,
                                onCancel: widget.onCancelReply,
                              ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _controller,
                                    focusNode: _focus,
                                    minLines: 1,
                                    maxLines: 6,
                                    keyboardType: TextInputType.multiline,
                                    textInputAction: TextInputAction.newline,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      letterSpacing: -0.4,
                                    ),
                                    decoration: const InputDecoration(
                                      hintText: 'Сообщение',
                                      isDense: true,
                                      filled: false,
                                      contentPadding: EdgeInsets.fromLTRB(
                                        16,
                                        13,
                                        4,
                                        13,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox.square(
                                  dimension: 46,
                                  child: IconButton(
                                    tooltip: 'Эмодзи, стикеры и GIF',
                                    icon: AppIcon(
                                      _panelOpen
                                          ? Icons.keyboard_outlined
                                          : Icons.emoji_emotions_outlined,
                                      size: 22,
                                    ),
                                    color: _panelOpen
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                    onPressed: _togglePanel,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    PressScale(
                      scale: 1.08,
                      child: LiquidGlass(
                        width: 46,
                        height: 46,
                        color: _hasText ? scheme.primary : null,
                        child: IconButton(
                          tooltip: 'Отправить',
                          icon: const AppIcon(Icons.send_rounded),
                          color: scheme.onPrimary,
                          onPressed: _hasText ? _send : null,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_panelOpen)
                  LiquidGlass(
                    radius: 28,
                    style: LiquidGlassStyle.thick,
                    child: EmojiPanel(
                      onEmoji: _insert,
                      onSticker: widget.onSticker,
                      onGif: widget.onGif,
                      recentStickers: widget.recentStickers,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AppPlatform.isCupertino) return _glass(context);
    final scheme = Theme.of(context).colorScheme;
    final reply = widget.replyTo;

    return Material(
      color: scheme.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.maxWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSize(
                    duration: Motion.medium,
                    curve: Motion.enter,
                    alignment: Alignment.bottomCenter,
                    child: reply == null
                        ? const SizedBox(width: double.infinity)
                        : _ReplyBar(
                            author: widget.replyAuthor ?? '',
                            text: reply.preview,
                            onCancel: widget.onCancelReply,
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Builder(
                          builder: (buttonContext) => IconButton(
                            tooltip: 'Прикрепить',
                            icon: const AppIcon(Icons.attach_file),
                            color: scheme.onSurfaceVariant,
                            onPressed: () => _attach(buttonContext),
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            focusNode: _focus,
                            autofocus: Adaptive.isDesktop,
                            minLines: 1,
                            maxLines: 6,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.newline,
                            textCapitalization: TextCapitalization.sentences,
                            style: const TextStyle(fontSize: 16),
                            decoration: InputDecoration(
                              hintText: 'Сообщение',
                              isDense: true,
                              filled: true,
                              fillColor: scheme.surfaceContainerHighest,
                              contentPadding: const EdgeInsets.fromLTRB(
                                14,
                                11,
                                4,
                                11,
                              ),
                              suffixIconConstraints: const BoxConstraints(
                                minWidth: 40,
                                minHeight: 40,
                              ),
                              suffixIcon: IconButton(
                                tooltip: 'Эмодзи, стикеры и GIF',
                                visualDensity: VisualDensity.compact,
                                icon: AppIcon(
                                  _panelOpen
                                      ? Icons.keyboard_outlined
                                      : Icons.emoji_emotions_outlined,
                                  size: 22,
                                ),
                                color: _panelOpen
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                                onPressed: _togglePanel,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radius,
                                ),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton.filled(
                          tooltip: 'Отправить',
                          icon: const AppIcon(Icons.send_rounded, size: 20),
                          style: IconButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppTheme.radius,
                              ),
                            ),
                          ),
                          onPressed: _hasText ? _send : null,
                        ),
                      ],
                    ),
                  ),
                  AnimatedSize(
                    duration: Motion.medium,
                    curve: Motion.enter,
                    alignment: Alignment.topCenter,
                    child: _panelOpen
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(color: scheme.outlineVariant),
                              ),
                            ),
                            child: EmojiPanel(
                              onEmoji: _insert,
                              onSticker: widget.onSticker,
                              onGif: widget.onGif,
                              recentStickers: widget.recentStickers,
                            ),
                          )
                        : const SizedBox(width: double.infinity),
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

class _ReplyBar extends StatelessWidget {
  const _ReplyBar({required this.author, required this.text, this.onCancel});

  final String author;
  final String text;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
      child: Row(
        children: [
          AppIcon(Icons.reply, color: scheme.primary, size: 22),
          const SizedBox(width: 10),
          Container(width: 2, height: 34, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                ),
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Отменить ответ',
            icon: const AppIcon(Icons.close, size: 20),
            onPressed: onCancel,
          ),
        ],
      ),
    );
  }
}
