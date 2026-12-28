import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../hub_ui.dart';

class HubTaskTile extends StatelessWidget {
  const HubTaskTile({
    super.key,
    required this.task,
    required this.columns,
    required this.now,
    required this.onTap,
    this.showColumn = false,
  });

  final HubTask task;
  final List<HubColumn> columns;
  final DateTime now;
  final VoidCallback onTap;
  final bool showColumn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      color: scheme.onSurfaceVariant,
    );
    final column = hubColumnOf(task);
    final due = task.dueOn;
    final finished = hubFinished(task);
    final left = due == null ? 0 : hubDaysLeft(due, now);
    Widget count(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(icon, size: 14, color: scheme.onSurfaceVariant),
        const SizedBox(width: 3),
        Text(text, style: muted),
      ],
    );
    return HubPanel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  task.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              if (task.important)
                const Padding(
                  padding: EdgeInsets.only(left: 8, top: 2),
                  child: AppIcon(
                    Icons.star_rounded,
                    size: 16,
                    color: Color(0xFFD97706),
                  ),
                ),
            ],
          ),
          if (task.project.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              task.project,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: muted,
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (showColumn)
                AppTag(
                  label: hubColumnLabel(column, columns),
                  color: hubColumnColor(column),
                  dot: true,
                ),
              if (task.priority != HubPriority.normal)
                AppTag(
                  label: task.priority.label,
                  color: hubPriorityColors[task.priority]!,
                  icon: Icons.flag_outlined,
                ),
              if (due != null)
                AppTag(
                  label: finished
                      ? hubDate(due)
                      : '${hubDate(due)} · ${hubDueText(due, now)}',
                  color: finished || left > 1
                      ? hubGray
                      : left < 0
                      ? hubRed
                      : hubAmber,
                  icon: Icons.event_outlined,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final person in task.assignees.take(3))
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: HubAvatar(id: person.id, name: person.name, size: 24),
                ),
              Expanded(
                child: Text(
                  switch (task.assignees) {
                    [] => 'Без исполнителя',
                    [final one] => hubPersonName(
                      one.id,
                      const [],
                      known: one.name,
                    ),
                    final many when many.length > 3 => '+${many.length - 3}',
                    _ => '',
                  },
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
              ),
              if (task.checkTotal > 0)
                count(
                  Icons.checklist_rounded,
                  '${task.checkDone}/${task.checkTotal}',
                ),
              if (task.fileCount > 0) ...[
                const SizedBox(width: 10),
                count(Icons.attach_file_rounded, '${task.fileCount}'),
              ],
              if (task.commentCount > 0) ...[
                const SizedBox(width: 10),
                count(
                  Icons.chat_bubble_outline_rounded,
                  '${task.commentCount}',
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class HubTaskList extends StatefulWidget {
  const HubTaskList({
    super.key,
    required this.groups,
    required this.columns,
    required this.onOpen,
    this.showColumn = false,
    this.header = const [],
    this.padding,
  });

  final List<HubGroup> groups;
  final List<HubColumn> columns;
  final ValueChanged<HubTask> onOpen;
  final bool showColumn;
  final List<Widget> header;
  final EdgeInsetsGeometry? padding;

  @override
  State<HubTaskList> createState() => _HubTaskListState();
}

class _HubTaskListState extends State<HubTaskList> {
  final _toggled = <String>{};

  bool _open(HubGroup group) {
    final folded =
        widget.groups.length > 1 &&
        (group.id == 'done' || group.id == 'completed');
    return folded == _toggled.contains(group.id);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final rows = <(HubGroup, HubTask?)>[
      for (final group in widget.groups) ...[
        (group, null),
        if (_open(group))
          for (final task in group.tasks) (group, task),
      ],
    ];
    final top = widget.header.length;
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: widget.padding,
      itemCount: top + rows.length,
      itemBuilder: (context, index) {
        if (index < top) return widget.header[index];
        final (group, task) = rows[index - top];
        if (task != null) {
          return HubTaskTile(
            key: ValueKey('hub-task-${task.id}'),
            task: task,
            columns: widget.columns,
            now: now,
            showColumn: widget.showColumn,
            onTap: () => widget.onOpen(task),
          );
        }
        return HubGroupHeader(
          key: ValueKey('hub-group-${group.id}'),
          label: group.label,
          count: group.tasks.length,
          color: group.id.startsWith('due-')
              ? (group.id == 'due-0' ? hubRed : hubGray)
              : hubColumnColor(group.id),
          open: _open(group),
          onTap: () => setState(() {
            if (!_toggled.remove(group.id)) _toggled.add(group.id);
          }),
        );
      },
    );
  }
}

class HubGroupHeader extends StatelessWidget {
  const HubGroupHeader({
    super.key,
    required this.label,
    required this.count,
    required this.color,
    required this.open,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: label,
                    children: [
                      TextSpan(
                        text: '  $count',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              AppIcon(
                open
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
