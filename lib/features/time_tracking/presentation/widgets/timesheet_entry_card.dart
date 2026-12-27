import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/time_entry.dart';
import '../../domain/timesheet_dates.dart';
import '../tt_palette.dart';

class TimesheetEntryCard extends StatelessWidget {
  const TimesheetEntryCard({
    super.key,
    required this.entry,
    required this.showDate,
    required this.timerRunning,
    required this.busy,
    required this.onStart,
    required this.onDelete,
    this.onEdit,
    this.editsBlocked = false,
  });

  final TimeEntry entry;
  final bool showDate;
  final bool timerRunning;
  final bool busy;
  final bool editsBlocked;
  final VoidCallback onStart;
  final VoidCallback onDelete;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final project = (entry.projectName ?? '').trim();
    final client = (entry.clientName ?? '').trim();
    final task = entry.taskLabel.trim();
    final notes = entry.notesLine.trim();
    final title = project.isNotEmpty
        ? project
        : (task.isNotEmpty ? task : 'Без проекта');
    final showTask = project.isNotEmpty && task.isNotEmpty;
    final accent = _projectAccent(entry.projectId ?? entry.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.ttBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: editsBlocked ? null : onEdit,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4, color: accent),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: title,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                        height: 1.25,
                                        color: scheme.ttTextStrong,
                                      ),
                                    ),
                                    if (client.isNotEmpty)
                                      TextSpan(
                                        text: ' ($client)',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13,
                                          height: 1.25,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                  ],
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (!entry.isBillable) ...[
                              const SizedBox(width: 6),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 130,
                                ),
                                child: const _NonBillableBadge(),
                              ),
                            ],
                          ],
                        ),
                        if (showTask) ...[
                          const SizedBox(height: 3),
                          Text(
                            task,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _metaStyle(context),
                          ),
                        ],
                        if (notes.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            notes,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _metaStyle(context),
                          ),
                        ],
                        if (showDate) ...[
                          const SizedBox(height: 2),
                          Text(entry.workDate, style: _metaStyle(context)),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        TimesheetDates.formatClock(entry.durationSeconds),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: scheme.ttTextStrong,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Действия',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 32,
                        ),
                        onPressed: () => _openActions(context),
                        icon: AppIcon(
                          Icons.more_horiz_rounded,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openActions(BuildContext context) async {
    final notes = entry.notesLine.trim();
    final canStart = !busy && !timerRunning && !editsBlocked;
    final canEdit = onEdit != null && !editsBlocked;
    final canCopy = notes.isNotEmpty;
    final canDelete = !editsBlocked;
    final project = (entry.projectName ?? '').trim();
    final client = (entry.clientName ?? '').trim();
    final task = entry.taskLabel.trim();
    final title = project.isNotEmpty
        ? project
        : (task.isNotEmpty ? task : 'Запись времени');

    final scheme = Theme.of(context).colorScheme;
    final action = await showAppActionSheet<_EntryAction>(
      context: context,
      useRootNavigator: true,
      icon: Icons.schedule_rounded,
      title: title,
      subtitle: [
        if (client.isNotEmpty) client,
        if (task.isNotEmpty) task,
      ].join(' · '),
      trailing: Text(
        TimesheetDates.formatClock(entry.durationSeconds),
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: scheme.primary,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      actions: [
        AppSheetActionItem(
          value: _EntryAction.start,
          icon: Icons.play_arrow_rounded,
          label: 'Старт',
          hint: canStart
              ? 'Запустить таймер по этой записи'
              : (timerRunning ? 'Таймер уже запущен' : 'Недоступно'),
          enabled: canStart,
          emphasize: true,
        ),
        AppSheetActionItem(
          value: _EntryAction.edit,
          icon: Icons.edit_outlined,
          label: 'Изменить',
          hint: 'Редактировать время и детали',
          enabled: canEdit,
        ),
        AppSheetActionItem(
          value: _EntryAction.copy,
          icon: Icons.copy_all_outlined,
          label: 'Копировать',
          hint: canCopy ? 'Скопировать заметку в буфер' : 'Нет текста заметки',
          enabled: canCopy,
        ),
        AppSheetActionItem(
          value: _EntryAction.delete,
          icon: Icons.delete_outline_rounded,
          label: 'Удалить',
          hint: 'Удалить запись без восстановления',
          enabled: canDelete,
          danger: true,
          separated: true,
        ),
      ],
    );

    if (!context.mounted || action == null) return;
    switch (action) {
      case _EntryAction.start:
        onStart();
      case _EntryAction.edit:
        onEdit?.call();
      case _EntryAction.copy:
        await _copyNotes(context, notes);
      case _EntryAction.delete:
        onDelete();
    }
  }

  Future<void> _copyNotes(BuildContext context, String notes) async {
    if (notes.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Нечего копировать')));
      return;
    }
    await Clipboard.setData(ClipboardData(text: notes));
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Заметка скопирована')));
  }

  TextStyle? _metaStyle(BuildContext context) {
    return Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.ttTextMuted,
      fontSize: 12,
      height: 1.25,
    );
  }

  static Color _projectAccent(String seed) {
    var h = 0;
    for (final unit in seed.codeUnits) {
      h = (31 * h + unit) & 0xFFFFFFFF;
    }
    final hue = h % 360;
    return HSLColor.fromAHSL(1, hue.toDouble(), 0.52, 0.40).toColor();
  }
}

enum _EntryAction { start, edit, copy, delete }

class _NonBillableBadge extends StatelessWidget {
  const _NonBillableBadge();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.ttTrack,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Non-billable',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: scheme.ttTextMuted,
          fontWeight: FontWeight.w600,
          fontSize: 10,
          height: 1.2,
        ),
      ),
    );
  }
}
