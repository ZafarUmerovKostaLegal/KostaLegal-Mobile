import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/todo_logic.dart';
import '../../domain/todo_models.dart';
import '../bloc/todo_cubit.dart';
import '../todo_ui.dart';

class TodoCountBadge extends StatelessWidget {
  const TodoCountBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 24),
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: context.todoScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      '$count',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: context.todoScheme.onSurfaceVariant,
      ),
    ),
  );
}

class TodoColumnHeader extends StatelessWidget {
  const TodoColumnHeader({super.key, required this.view, required this.state});

  final TodoColumnView view;
  final TodoState state;

  TodoColumn get _column => view.column;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final customised =
        (state.sorts[_column.id] ?? TodoSort.board) != TodoSort.board ||
        state.hideCompleted.contains(_column.id);
    Widget button(
      IconData icon,
      String tooltip,
      VoidCallback onTap, {
      bool active = false,
    }) => SizedBox(
      width: 34,
      height: 40,
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: tooltip,
        onPressed: onTap,
        icon: AppIcon(
          icon,
          size: 19,
          color: active ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
    );
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: todoColor(_column.color),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _column.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 6),
            TodoCountBadge(view.all.length),
            button(
              Icons.sort_rounded,
              'Сортировка',
              () => _sort(context),
              active: customised,
            ),
            if (state.access.canEditStructure)
              button(Icons.more_horiz_rounded, 'Ещё', () => _more(context)),
            button(
              Icons.keyboard_double_arrow_left_rounded,
              'Свернуть колонку',
              () => context.todo.toggleCollapsed(_column),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sort(BuildContext context) async {
    const options = [
      (TodoSort.board, Icons.view_kanban_outlined, 'Порядок доски'),
      (TodoSort.az, Icons.sort_by_alpha_rounded, 'А → Я'),
      (TodoSort.za, Icons.sort_by_alpha_rounded, 'Я → А'),
      (TodoSort.newest, Icons.arrow_downward_rounded, 'Новые сверху'),
      (TodoSort.oldest, Icons.arrow_upward_rounded, 'Старые сверху'),
      (TodoSort.doneLast, Icons.check_rounded, 'Выполненные вниз'),
    ];
    final cubit = context.todo;
    final current = state.sorts[_column.id] ?? TodoSort.board;
    final picked = await showAppActionSheet<Object>(
      context: context,
      caption: 'Сортировка и фильтр',
      title: _column.title,
      icon: Icons.sort_rounded,
      actions: [
        for (final (value, icon, label) in options)
          AppSheetActionItem(
            value: value,
            icon: icon,
            label: label,
            selected: value == current,
          ),
        AppSheetActionItem(
          value: 'hide',
          icon: Icons.visibility_off_outlined,
          label: 'Скрыть выполненные',
          selected: state.hideCompleted.contains(_column.id),
          separated: true,
        ),
      ],
    );
    if (picked is TodoSort) cubit.setSort(_column.id, picked);
    if (picked == 'hide') cubit.toggleHideCompleted(_column.id);
  }

  Future<void> _more(BuildContext context) async {
    final cubit = context.todo;
    final action = await showAppActionSheet<String>(
      context: context,
      caption: 'Колонка',
      title: _column.title,
      icon: Icons.view_column_outlined,
      actions: [
        const AppSheetActionItem(
          value: 'rename',
          icon: Icons.edit_outlined,
          label: 'Переименовать',
        ),
        AppSheetActionItem(
          value: 'cards',
          icon: Icons.inventory_2_outlined,
          label: 'Архивировать все карточки',
          enabled: view.all.isNotEmpty,
          separated: true,
        ),
        const AppSheetActionItem(
          value: 'list',
          icon: Icons.archive_outlined,
          label: 'Архивировать список',
        ),
        const AppSheetActionItem(
          value: 'delete',
          icon: Icons.delete_outline_rounded,
          label: 'Удалить колонку',
          danger: true,
        ),
      ],
    );
    if (!context.mounted) return;
    switch (action) {
      case 'rename':
        final title = await showAppTextPromptSheet(
          context: context,
          caption: 'Колонка',
          title: 'Переименовать колонку',
          confirmLabel: 'Сохранить',
          hint: 'Название колонки',
          initialValue: _column.title,
          minLines: 1,
          maxLines: 1,
          maxLength: 200,
          required: true,
        );
        if (title != null && title != _column.title) {
          await cubit.renameColumn(_column.id, title);
        }
      case 'cards':
        final ok = await showAppConfirmSheet(
          context: context,
          title: 'Архивировать все карточки?',
          message:
              'Карточки колонки «${_column.title}» переедут в архив, '
              'их можно будет вернуть.',
          confirmLabel: 'Архивировать',
          icon: Icons.archive_outlined,
        );
        if (ok) await cubit.archiveColumnCards(_column.id);
      case 'list':
        await cubit.setColumnArchived(_column.id, archived: true);
      case 'delete':
        final ok = await showAppConfirmSheet(
          context: context,
          title: 'Удалить колонку?',
          message:
              'Колонка «${_column.title}» будет удалена вместе с карточками. '
              'Это нельзя отменить.',
          confirmLabel: 'Удалить',
          icon: Icons.delete_outline_rounded,
          danger: true,
        );
        if (ok) await cubit.deleteColumn(_column.id);
    }
  }
}
