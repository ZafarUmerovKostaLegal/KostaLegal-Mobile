import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../../core/widgets/app_icon.dart';
import '../../core/format.dart';
import '../../core/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../models/models.dart';
import 'checklist_card.dart';
import 'emoji_panel.dart';
import 'poll_card.dart';
import 'server_attachment.dart';

class BoardActions {
  const BoardActions({
    required this.onVote,
    required this.onClosePoll,
    required this.onToggleTask,
    required this.onAddTask,
    required this.onRemoveTask,
    this.canClosePoll = false,
  });

  final void Function(int pollId, int option) onVote;
  final ValueChanged<int> onClosePoll;
  final void Function(int checklistId, int taskId) onToggleTask;
  final Future<String?> Function(int checklistId, String text) onAddTask;
  final void Function(int checklistId, int taskId) onRemoveTask;
  final bool canClosePoll;
}

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.maxWidth,
    required this.isLastInGroup,
    required this.onToggleReaction,
    this.sender,
    this.reply,
    this.replyAuthor = '',
    this.textScale = 1,
    this.onOpenFile,
    this.board,
    this.query = '',
    this.highlighted = false,
    this.onOpenReply,
  });

  final Message message;
  final double maxWidth;

  final bool isLastInGroup;
  final ValueChanged<String> onToggleReaction;

  final AppUser? sender;

  final Message? reply;
  final String replyAuthor;

  final double textScale;

  final VoidCallback? onOpenFile;
  final BoardActions? board;
  final String query;
  final bool highlighted;
  final VoidCallback? onOpenReply;

  Widget _board(Widget metaRow, Widget card) => SizedBox(
    width: math.min(360.0, maxWidth - 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card,
        const SizedBox(height: 2),
        Align(alignment: Alignment.centerRight, child: metaRow),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final mine = message.isMine;
    final bg = mine ? colors.bubbleOut : colors.bubbleIn;
    final fg = mine ? colors.onBubbleOut : colors.onBubbleIn;
    final meta = mine ? colors.metaOut : colors.metaIn;
    final accent = scheme.primary;

    const big = Radius.circular(14);
    const small = Radius.circular(4);
    final radius = BorderRadius.only(
      topLeft: big,
      topRight: big,
      bottomLeft: !mine && isLastInGroup ? small : big,
      bottomRight: mine && isLastInGroup ? small : big,
    );

    final sender = this.sender;
    final reply = this.reply;
    final metaRow = _Meta(message: message, color: meta, readColor: accent);

    final Widget content;
    switch (message.kind) {
      case MessageKind.text:
        content = Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          runSpacing: 2,
          children: [
            HighlightedText(
              message.deleted ? 'Сообщение удалено' : message.text,
              query: query,
              style: TextStyle(
                color: message.deleted ? meta : fg,
                fontSize: 16 * textScale,
                height: 1.35,
                fontStyle: message.deleted
                    ? FontStyle.italic
                    : FontStyle.normal,
              ),
            ),
            metaRow,
          ],
        );
      case MessageKind.image:
        content = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message.attachments.isNotEmpty)
              for (final (i, a) in message.attachments.indexed) ...[
                if (i > 0) const SizedBox(height: 4),
                a.isImage
                    ? ServerImage(
                        attachment: a,
                        width: math.min(320.0, maxWidth - 26),
                      )
                    : ServerFile(
                        attachment: a,
                        fg: fg,
                        meta: meta,
                        accent: accent,
                      ),
              ]
            else
              GestureDetector(
                onTap: onOpenFile,
                child: _ImageContent(
                  width: math.min(320.0, maxWidth - 26),
                  path: message.filePath,
                ),
              ),
            if (message.text.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                message.text,
                style: TextStyle(color: fg, fontSize: 15 * textScale),
              ),
            ],
            const SizedBox(height: 4),
            metaRow,
          ],
        );
      case MessageKind.file:
        content = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message.attachments.isNotEmpty)
              for (final (i, a) in message.attachments.indexed) ...[
                if (i > 0) const SizedBox(height: 8),
                a.isImage
                    ? ServerImage(
                        attachment: a,
                        width: math.min(320.0, maxWidth - 26),
                      )
                    : ServerFile(
                        attachment: a,
                        fg: fg,
                        meta: meta,
                        accent: accent,
                      ),
              ]
            else
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onOpenFile,
                child: _FileContent(
                  message: message,
                  fg: fg,
                  meta: meta,
                  accent: accent,
                ),
              ),
            if (message.text.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                message.text,
                style: TextStyle(color: fg, fontSize: 15 * textScale),
              ),
            ],
            const SizedBox(height: 2),
            metaRow,
          ],
        );
      case MessageKind.poll:
        content = _board(
          metaRow,
          PollCard(
            poll: message.poll!,
            fg: fg,
            meta: meta,
            accent: accent,
            textScale: textScale,
            onVote: (option) => board?.onVote(message.poll!.id, option),
            onClose: board?.canClosePoll == true
                ? () => board!.onClosePoll(message.poll!.id)
                : null,
          ),
        );
      case MessageKind.checklist:
        final id = message.checklist!.id;
        content = _board(
          metaRow,
          ChecklistCard(
            checklist: message.checklist!,
            fg: fg,
            meta: meta,
            accent: accent,
            textScale: textScale,
            onToggle: (task) => board?.onToggleTask(id, task),
            onAdd: (text) =>
                board?.onAddTask(id, text) ?? Future<String?>.value(),
            onRemove: (task) => board?.onRemoveTask(id, task),
          ),
        );
      case MessageKind.gif:
        content = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: math.min(240.0, maxWidth - 26),
              height: 180,
              child: ChatGifImage(url: message.mediaUrl!),
            ),
            const SizedBox(height: 4),
            metaRow,
          ],
        );
      case MessageKind.sticker:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: mine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Text(
              message.text,
              style: const TextStyle(fontSize: 72, height: 1.1),
            ),
            const SizedBox(height: 2),
            _Meta(message: message, color: colors.metaIn, readColor: accent),
          ],
        );
    }

    return AnimatedContainer(
      duration: Motion.medium,
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 7),
      decoration: BoxDecoration(
        color: highlighted
            ? Color.alphaBlend(accent.withValues(alpha: 0.24), bg)
            : bg,
        borderRadius: radius,
        border: mine ? null : Border.all(color: colors.bubbleBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (sender != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                sender.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: accent,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if (reply != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onOpenReply,
                child: _ReplyQuote(
                  author: replyAuthor,
                  text: reply.preview,
                  accent: accent,
                  fg: fg,
                ),
              ),
            ),
          content,
          AnimatedSize(
            duration: Motion.medium,
            curve: Motion.enter,
            alignment: Alignment.topLeft,
            child: message.reactions.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final entry in message.reactions.entries)
                          _ReactionChip(
                            key: ValueKey(entry.key),
                            emoji: entry.key,
                            count: entry.value,
                            selected: message.myReactions.contains(entry.key),
                            fg: fg,
                            accent: accent,
                            onTap: () => onToggleReaction(entry.key),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class HighlightedText extends StatelessWidget {
  const HighlightedText(
    this.text, {
    super.key,
    required this.query,
    this.style,
  });

  final String text;
  final String query;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return Text(text, style: style);
    final lower = text.toLowerCase();
    if (lower.length != text.length) return Text(text, style: style);
    final spans = <TextSpan>[];
    var from = 0;
    for (
      var at = lower.indexOf(needle);
      at >= 0;
      at = lower.indexOf(needle, from)
    ) {
      if (at > from) spans.add(TextSpan(text: text.substring(from, at)));
      from = at + needle.length;
      spans.add(
        TextSpan(
          text: text.substring(at, from),
          style: const TextStyle(
            backgroundColor: Color(0xFFFFE082),
            color: Color(0xFF1B1B1F),
          ),
        ),
      );
    }
    if (spans.isEmpty) return Text(text, style: style);
    if (from < text.length) spans.add(TextSpan(text: text.substring(from)));
    return Text.rich(TextSpan(children: spans), style: style);
  }
}

class _Meta extends StatelessWidget {
  const _Meta({
    required this.message,
    required this.color,
    required this.readColor,
  });

  final Message message;
  final Color color;
  final Color readColor;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: color, fontSize: 12.5, height: 1.2);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message.edited) Text('изм. ', style: style),
        Text(formatClock(message.time), style: style),
        if (message.isMine) ...[
          const SizedBox(width: 3),
          AnimatedSwitcher(
            duration: Motion.fast,
            child: AppIcon(
              switch (message.status) {
                MessageStatus.sending => Icons.schedule,
                MessageStatus.sent => Icons.done,
                MessageStatus.read => Icons.done_all,
              },
              key: ValueKey(message.status),
              size: 15,
              color: message.status == MessageStatus.read ? readColor : color,
            ),
          ),
        ],
      ],
    );
  }
}

class _ReplyQuote extends StatelessWidget {
  const _ReplyQuote({
    required this.author,
    required this.text,
    required this.accent,
    required this.fg,
  });

  final String author;
  final String text;
  final Color accent;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.08),
          border: Border(left: BorderSide(color: accent, width: 2)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: accent,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg.withValues(alpha: 0.75),
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReactionChip extends StatelessWidget {
  const _ReactionChip({
    super.key,
    required this.emoji,
    required this.count,
    required this.selected,
    required this.fg,
    required this.accent,
    required this.onTap,
  });

  final String emoji;
  final int count;
  final bool selected;
  final Color fg;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.fast,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.14)
              : fg.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: accent.withValues(alpha: selected ? 0.5 : 0),
          ),
        ),
        child: Text(
          '$emoji $count',
          style: TextStyle(
            color: selected ? accent : fg,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _ImageContent extends StatelessWidget {
  const _ImageContent({required this.width, this.path});

  final double width;

  final String? path;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final height = width * 0.66;
    final placeholder = Container(
      width: width,
      height: height,
      color: scheme.onSurface.withValues(alpha: 0.06),
      child: AppIcon(
        Icons.image_outlined,
        size: 40,
        color: scheme.onSurfaceVariant,
      ),
    );
    final path = this.path;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: path == null
          ? placeholder
          : Image.file(
              File(path),
              width: width,
              height: height,
              fit: BoxFit.cover,
              cacheWidth: (width * 2).round(),
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => placeholder,
            ),
    );
  }
}

class _FileContent extends StatelessWidget {
  const _FileContent({
    required this.message,
    required this.fg,
    required this.meta,
    required this.accent,
  });

  final Message message;
  final Color fg;
  final Color meta;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: AppIcon(Icons.description_outlined, color: accent, size: 21),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message.fileName ?? 'Файл',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                message.fileSize ?? '',
                style: TextStyle(color: meta, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
