import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/todo_logic.dart';
import '../../domain/todo_models.dart';
import '../bloc/todo_cubit.dart';
import '../todo_ui.dart';

Future<void> showTodoArchive(BuildContext context) =>
    showTodoSheet<void>(context, const TodoArchiveSheet(), expand: true);

class TodoArchiveSheet extends StatefulWidget {
  const TodoArchiveSheet({super.key});

  @override
  State<TodoArchiveSheet> createState() => _TodoArchiveSheetState();
}

class _TodoArchiveSheetState extends State<TodoArchiveSheet> {
  String _query = '';
  bool _lists = false;
  bool _clearing = false;

  Future<void> _clear(int count) async {
    final ok = await showAppConfirmSheet(
      context: context,
      title: 'Очистить архив?',
      message:
          'Будет удалено: ${todoCount(count, 'карточка', 'карточки', 'карточек')}. '
          'Это нельзя отменить.',
      confirmLabel: 'Очистить',
      icon: Icons.delete_sweep_outlined,
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _clearing = true);
    await context.todo.clearArchive();
    if (mounted) setState(() => _clearing = false);
  }

  Future<void> _delete(String title, Future<void> Function() action) async {
    final ok = await showAppConfirmSheet(
      context: context,
      title: 'Удалить навсегда?',
      message: '«$title» нельзя будет вернуть.',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (ok) await action();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<TodoCubit, TodoState>(
    builder: (context, state) {
      final cubit = context.todo;
      final query = normalizeTodoSearch(_query);
      final all = state.archive(cubit.now());
      final cards = [
        for (final item in all)
          if (todoCardMatches(item.card, query)) item,
      ];
      final allLists = state.board?.archivedColumns ?? const <TodoColumn>[];
      final lists = [
        for (final c in allLists)
          if (normalizeTodoSearch(c.title).contains(query)) c,
      ];
      final editCards = state.access.canEditCards;
      final editLists = state.access.canEditStructure;
      return AppSheetLayout(
        header: AppSheetHeader(
          icon: Icons.inventory_2_outlined,
          caption: state.board?.title,
          title: 'Архив',
          onClose: () => Navigator.of(context).pop(),
        ),
        bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSegmentedControl<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text('Карточки ${all.length}'),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Списки ${allLists.length}'),
                ),
              ],
              selected: {_lists},
              onSelectionChanged: (v) => setState(() => _lists = v.first),
            ),
            const SizedBox(height: 10),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: todoField(
                context,
                'Поиск в архиве...',
                icon: Icons.search_rounded,
              ),
            ),
            const SizedBox(height: 12),
            if (state.error != null) ...[
              TodoHint(state.error!, error: true),
              const SizedBox(height: 10),
            ],
            if (_lists) ...[
              if (lists.isEmpty)
                TodoEmpty(
                  icon: Icons.view_column_outlined,
                  title: allLists.isEmpty
                      ? 'Нет архивных списков'
                      : 'Ничего не найдено',
                  text: allLists.isEmpty
                      ? 'Архивируйте колонку через меню «⋯» — '
                            'список можно будет вернуть отсюда'
                      : null,
                ),
              for (final column in lists)
                _ArchiveRow(
                  title: column.title,
                  subtitle: 'Карточек: ${column.activeCards.length}',
                  onRestore: editLists
                      ? () =>
                            cubit.setColumnArchived(column.id, archived: false)
                      : null,
                  onDelete: editLists
                      ? () => _delete(
                          column.title,
                          () => cubit.deleteColumn(column.id),
                        )
                      : null,
                ),
            ] else ...[
              if (cards.isEmpty)
                TodoEmpty(
                  icon: Icons.inventory_2_outlined,
                  title: all.isEmpty ? 'Архив пуст' : 'Ничего не найдено',
                  text: all.isEmpty
                      ? 'Архивированные карточки будут отображаться здесь'
                      : null,
                ),
              for (final item in cards)
                _ArchiveRow(
                  title: item.card.title,
                  subtitle: [
                    'из «${item.columnTitle}»',
                    if (item.date != null) todoShortDate(item.date!),
                    if (item.card.fromCalendar) 'Outlook',
                  ].join(' · '),
                  onRestore:
                      editCards &&
                          (!item.card.fromCalendar ||
                              state.archivedEvents.contains(
                                item.card.calendarEventId,
                              ))
                      ? () => cubit.restoreCard(item)
                      : null,
                  onDelete: !editCards
                      ? null
                      : item.card.fromCalendar
                      ? () => cubit.deleteArchivedCard(item)
                      : () => _delete(
                          item.card.title,
                          () => cubit.deleteArchivedCard(item),
                        ),
                ),
            ],
          ],
        ),
        footer: !_lists && editCards && all.isNotEmpty
            ? SizedBox(
                height: 42,
                child: OutlinedButton.icon(
                  onPressed: _clearing ? null : () => _clear(all.length),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.todoScheme.error,
                    side: BorderSide(
                      color: context.todoScheme.error.withValues(alpha: 0.4),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const AppIcon(Icons.delete_sweep_outlined, size: 19),
                  label: Text(
                    _clearing ? 'Удаление…' : 'Очистить архив (${all.length})',
                  ),
                ),
              )
            : null,
      );
    },
  );
}

class _ArchiveRow extends StatelessWidget {
  const _ArchiveRow({
    required this.title,
    required this.subtitle,
    required this.onRestore,
    required this.onDelete,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onRestore;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                TodoHint(subtitle),
              ],
            ),
          ),
          if (onRestore != null)
            IconButton(
              tooltip: 'Восстановить',
              onPressed: onRestore,
              icon: AppIcon(
                Icons.unarchive_outlined,
                size: 20,
                color: scheme.primary,
              ),
            ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Удалить',
              onPressed: onDelete,
              icon: AppIcon(
                Icons.delete_outline_rounded,
                size: 20,
                color: scheme.error,
              ),
            ),
          if (onRestore == null && onDelete == null)
            const SizedBox(height: 40, width: 10),
        ],
      ),
    );
  }
}
