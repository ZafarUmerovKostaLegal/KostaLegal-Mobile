import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../bloc/hub_task_cubit.dart';

class HubFieldRow extends StatelessWidget {
  const HubFieldRow({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.color,
    this.maxLines = 4,
    this.onTap,
    this.onClear,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? color;
  final int maxLines;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            if (icon case final icon?) ...[
              AppIcon(icon, size: 20, color: scheme.onSurfaceVariant),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppHint(label),
                    Text(
                      value,
                      maxLines: maxLines,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: color ?? scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (onClear case final onClear?)
              IconButton(
                tooltip: 'Убрать: $label',
                onPressed: onClear,
                icon: const AppIcon(Icons.close_rounded, size: 18),
              )
            else
              AppIcon(
                Icons.chevron_right_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}

class HubFileRow extends StatelessWidget {
  const HubFileRow({
    super.key,
    required this.file,
    required this.state,
    required this.onOpen,
    required this.onSave,
    this.onDelete,
  });

  final HubFile file;
  final HubTaskState state;
  final ValueChanged<HubFile> onOpen;
  final ValueChanged<HubFile> onSave;
  final ValueChanged<HubFile>? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final idle = state.busy == null;
    final delete = onDelete;
    return InkWell(
      key: ValueKey('hub-file-${file.id}'),
      onTap: idle ? () => onOpen(file) : null,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            AppIcon(
              Icons.insert_drive_file_outlined,
              size: 22,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  AppHint(
                    [
                      if (file.size.isNotEmpty) file.size,
                      if (file.createdAt != null) hubMoment(file.createdAt),
                    ].join(' · '),
                  ),
                ],
              ),
            ),
            if (state.busy == hubBusyFile(file.id))
              const SizedBox.square(
                dimension: 44,
                child: Center(
                  child: SizedBox.square(
                    dimension: 18,
                    child: AppSpinner(strokeWidth: 2),
                  ),
                ),
              )
            else ...[
              IconButton(
                tooltip: 'Скачать',
                onPressed: idle ? () => onSave(file) : null,
                icon: const AppIcon(Icons.download_rounded, size: 21),
              ),
              if (delete != null)
                IconButton(
                  tooltip: 'Удалить файл',
                  onPressed: idle ? () => delete(file) : null,
                  icon: const AppIcon(Icons.delete_outline_rounded, size: 21),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class HubCheckTile extends StatelessWidget {
  const HubCheckTile({
    super.key,
    required this.check,
    required this.files,
    required this.enabled,
    required this.onToggle,
    required this.onMore,
    required this.onDeleteNote,
  });

  final HubCheck check;
  final List<Widget> files;
  final bool enabled;
  final VoidCallback onToggle;
  final VoidCallback onMore;
  final ValueChanged<HubNote> onDeleteNote;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Checkbox.adaptive(
              value: check.done,
              semanticLabel: check.label,
              onChanged: enabled ? (_) => onToggle() : null,
            ),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: enabled ? onToggle : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    check.label,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                      decoration: check.done
                          ? TextDecoration.lineThrough
                          : null,
                      color: check.done
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Действия с пунктом',
              onPressed: enabled ? onMore : null,
              icon: const AppIcon(Icons.more_horiz_rounded, size: 20),
            ),
          ],
        ),
        if (check.notes.isNotEmpty || files.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 44, bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final note in check.notes)
                  Row(
                    children: [
                      Expanded(child: AppHint(note.text)),
                      IconButton(
                        tooltip: 'Удалить заметку',
                        onPressed: enabled ? () => onDeleteNote(note) : null,
                        icon: const AppIcon(Icons.close_rounded, size: 16),
                      ),
                    ],
                  ),
                ...files,
              ],
            ),
          ),
      ],
    );
  }
}

class HubCommentTile extends StatelessWidget {
  const HubCommentTile({
    super.key,
    required this.comment,
    required this.mine,
    required this.files,
  });

  final HubComment comment;
  final bool mine;
  final List<Widget> files;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: mine
            ? scheme.primary.withValues(alpha: 0.08)
            : scheme.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppHint(
              '${mine ? 'Вы' : comment.author} · '
              '${hubMoment(comment.createdAt)}',
            ),
            const SizedBox(height: 4),
            Text(
              comment.text,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: scheme.onSurface,
              ),
            ),
            ...files,
          ],
        ),
      ),
    );
  }
}

class HubEventTile extends StatelessWidget {
  const HubEventTile({super.key, required this.event, this.onTap});

  final HubEvent event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: AppIcon(
                Icons.history_rounded,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hubEventLabel(event.kind),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (event.task.isNotEmpty) AppHint('«${event.task}»'),
                  if (event.text.isNotEmpty && hubEventHasText(event.kind))
                    Text(
                      event.text,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.35,
                        color: scheme.onSurface,
                      ),
                    ),
                  AppHint(
                    [
                      if (event.actor.isNotEmpty) event.actor,
                      if (event.at case final at?)
                        event.task.isEmpty ? hubMoment(at) : hubClock(at),
                    ].join(' · '),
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
