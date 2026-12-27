import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../domain/todo_models.dart';
import '../todo_ui.dart';

class TodoCardTile extends StatelessWidget {
  const TodoCardTile({
    super.key,
    required this.card,
    required this.person,
    this.readOnly = false,
    this.onTap,
    this.onLongPress,
    this.onToggle,
    this.handle,
  });

  final TodoCard card;
  final TodoPerson Function(int id) person;
  final bool readOnly;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onToggle;
  final Widget? handle;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final calendar = card.fromCalendar;
    final total = card.checklist.length;
    final done = card.checklistDone;
    final members = card.participantIds;
    final radius = BorderRadius.circular(12);
    final chips = [
      if (card.dueAt != null)
        _Chip(
          icon: Icons.calendar_today_outlined,
          text: todoDayMonth(card.dueAt!),
          background: const Color(0xFFFEF3C7),
          foreground: const Color(0xFF92400E),
        ),
      if (!calendar && card.description.isNotEmpty)
        const _Chip(icon: Icons.notes_rounded, tooltip: 'Есть описание'),
      if (card.attachments.isNotEmpty)
        _Chip(
          icon: Icons.attach_file_rounded,
          text: '${card.attachments.length}',
        ),
      if (total > 0)
        _Chip(
          icon: Icons.check_box_outlined,
          text: '$done/$total',
          background: done == total ? const Color(0xFFDCFCE7) : null,
          foreground: done == total ? const Color(0xFF166534) : null,
        ),
    ];
    return Material(
      color: calendar
          ? Color.alphaBlend(
              todoOutlook.withValues(alpha: 0.07),
              scheme.surface,
            )
          : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: calendar
              ? todoOutlook.withValues(alpha: 0.35)
              : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (calendar) ...[
                _Line(
                  icon: Icons.calendar_month_outlined,
                  text: 'Outlook',
                  color: scheme.brightness == Brightness.dark
                      ? const Color(0xFF7CC0FF)
                      : todoOutlook,
                ),
                const SizedBox(height: 6),
              ],
              if (card.labels.isNotEmpty) ...[
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [for (final l in card.labels) TodoLabelChip(l)],
                ),
                const SizedBox(height: 8),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ?handle,
                  if (!calendar && !readOnly) ...[
                    TodoCheckCircle(done: card.completed, onTap: onToggle),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Text(
                        card.title,
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          decoration: card.completed
                              ? TextDecoration.lineThrough
                              : null,
                          color: card.completed
                              ? scheme.onSurfaceVariant
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (card.calendarTime != null) ...[
                const SizedBox(height: 6),
                _Line(
                  icon: Icons.schedule_rounded,
                  text: card.calendarTime!,
                  color: scheme.onSurfaceVariant,
                ),
              ],
              if (chips.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: chips),
              ],
              if (members.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final id in members.take(4))
                      Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: TodoAvatar(person: person(id), size: 24),
                      ),
                    if (members.length > 4)
                      Text(
                        '+${members.length - 4}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class TodoCheckCircle extends StatelessWidget {
  const TodoCheckCircle({super.key, required this.done, this.onTap});

  final bool done;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: done ? 'Снять отметку выполнено' : 'Отметить выполнено',
    child: InkResponse(
      onTap: onTap,
      radius: 20,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? todoDone : Colors.transparent,
          border: Border.all(
            width: 2,
            color: done ? todoDone : context.todoScheme.outline,
          ),
        ),
        child: done
            ? const AppIcon(Icons.check_rounded, size: 14, color: Colors.white)
            : null,
      ),
    ),
  );
}

class TodoLabelChip extends StatelessWidget {
  const TodoLabelChip(this.label, {super.key});

  final TodoLabel label;

  @override
  Widget build(BuildContext context) {
    final color = todoColor(label.color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          height: 1.2,
          fontWeight: FontWeight.w700,
          color: onTodoColor(color),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text, required this.color});

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppIcon(icon, size: 14, color: color),
      const SizedBox(width: 5),
      Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    ],
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    this.text,
    this.tooltip,
    this.background,
    this.foreground,
  });

  final IconData icon;
  final String? text;
  final String? tooltip;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final color = foreground ?? scheme.onSurfaceVariant;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 14, color: color),
          if (text != null) ...[
            const SizedBox(width: 4),
            Text(
              text!,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ],
      ),
    );
    return tooltip == null ? chip : Tooltip(message: tooltip!, child: chip);
  }
}
