import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../bloc/ticket_detail_bloc.dart';
import '../ticket_ui.dart';
import 'ticket_detail_components.dart';

class TicketDetailComments extends StatelessWidget {
  const TicketDetailComments({
    super.key,
    required this.ready,
    required this.controller,
    required this.onSubmit,
  });

  final TicketDetailReady ready;
  final TextEditingController controller;
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );
    return TicketDetailPanel(
      title: 'Комментарии (${ready.comments.length})',
      icon: Icons.chat_bubble_outline_rounded,
      child: Column(
        children: [
          if (ready.comments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Пока нет комментариев',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            )
          else
            for (final (index, comment) in ready.comments.indexed)
              _CommentTile(
                index: index,
                author: ready.labelFor(comment.userId),
                content: comment.content,
                date: formatTicketDate(comment.createdAt),
                mine: comment.userId == ready.meId,
              ),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Добавить комментарий…',
              filled: true,
              fillColor: scheme.surface,
              border: border,
              enabledBorder: border,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: ready.sendingComment
                  ? null
                  : () {
                      onSubmit(controller.text);
                      controller.clear();
                    },
              icon: ready.sendingComment
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: AppSpinner(strokeWidth: 2, color: Colors.white),
                    )
                  : const AppIcon(Icons.send_rounded, size: 18),
              label: const Text('Отправить'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentTile extends StatefulWidget {
  const _CommentTile({
    required this.index,
    required this.author,
    required this.content,
    required this.date,
    required this.mine,
  });

  final int index;
  final String author;
  final String content;
  final String date;
  final bool mine;

  @override
  State<_CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<_CommentTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    Future<void>.delayed(
      Duration(milliseconds: 40 * widget.index.clamp(0, 10)),
      () {
        if (mounted) _ctrl.forward();
      },
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FadeTransition(
      opacity: _ctrl,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.05),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic)),
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: widget.mine
                ? const Color(0xFF4F46E5).withValues(alpha: 0.08)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: widget.mine
                  ? const Color(0xFF4F46E5).withValues(alpha: 0.18)
                  : scheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.author,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: widget.mine
                            ? const Color(0xFF4F46E5)
                            : scheme.primary,
                      ),
                    ),
                  ),
                  Text(
                    widget.date,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.content,
                style: const TextStyle(fontSize: 14.5, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
