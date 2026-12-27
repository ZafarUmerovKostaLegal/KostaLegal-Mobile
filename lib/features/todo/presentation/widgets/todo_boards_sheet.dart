import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/todo_logic.dart';
import '../../domain/todo_models.dart';
import '../bloc/todo_cubit.dart';
import '../todo_ui.dart';

Future<void> showTodoBoards(BuildContext context) =>
    showTodoSheet<void>(context, const TodoBoardsSheet());

Future<void> renameTodoBoard(
  BuildContext context,
  int boardId,
  String title,
) async {
  final cubit = context.todo;
  final next = await showAppTextPromptSheet(
    context: context,
    caption: 'Доска',
    title: 'Переименовать доску',
    confirmLabel: 'Сохранить',
    hint: 'Название доски',
    initialValue: title,
    minLines: 1,
    maxLines: 1,
    maxLength: 200,
    required: true,
  );
  if (next != null && next != title) await cubit.renameBoard(boardId, next);
}

class TodoBoardsSheet extends StatefulWidget {
  const TodoBoardsSheet({super.key});

  @override
  State<TodoBoardsSheet> createState() => _TodoBoardsSheetState();
}

class _TodoBoardsSheetState extends State<TodoBoardsSheet> {
  String _query = '';

  Future<void> _create() async {
    final created = await showTodoSheet<bool>(context, const TodoBoardForm());
    if (created == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<TodoCubit, TodoState>(
    builder: (context, state) {
      final query = normalizeTodoSearch(_query);
      final boards = [
        for (final b in state.boards.items)
          if (normalizeTodoSearch(b.displayTitle).contains(query)) b,
      ];
      return AppSheetLayout(
        header: AppSheetHeader(
          icon: Icons.dashboard_outlined,
          caption: 'Список дел',
          title: 'Ваши доски',
          onClose: () => Navigator.of(context).pop(),
        ),
        bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: todoField(
                context,
                'Поиск досок',
                icon: Icons.search_rounded,
              ),
            ),
            const SizedBox(height: 14),
            if (boards.isEmpty)
              TodoEmpty(
                icon: Icons.dashboard_outlined,
                title: state.boards.items.isEmpty
                    ? 'Пока нет досок'
                    : 'Ничего не найдено',
              )
            else
              LayoutBuilder(
                builder: (context, box) {
                  final perRow = box.maxWidth >= 520 ? 3 : 2;
                  final width = (box.maxWidth - 12 * (perRow - 1)) / perRow;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final b in boards)
                        SizedBox(
                          width: width,
                          child: _BoardTile(
                            board: b,
                            current: b.id == state.board?.id,
                            onTap: () {
                              context.todo.openBoard(b.id);
                              Navigator.of(context).pop();
                            },
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
        footer: AppSheetFooterButtons(
          primaryLabel: 'Новая доска',
          secondaryLabel: 'Закрыть',
          onPrimary: _create,
        ),
      );
    },
  );
}

class _BoardTile extends StatelessWidget {
  const _BoardTile({
    required this.board,
    required this.current,
    required this.onTap,
  });

  final TodoBoardSummary board;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final color = todoColor(board.color, scheme.primary);
    final cover = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.25)!],
        ),
      ),
    );
    return Semantics(
      selected: current,
      child: Material(
        color: scheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            width: current ? 2 : 1,
            color: current ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 76,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    cover,
                    if (board.backgroundPath != null)
                      TodoMediaImage(
                        path: board.backgroundPath!,
                        cacheWidth: 480,
                        placeholder: const SizedBox.shrink(),
                      ),
                    if (board.visibility == 'shared')
                      const Positioned(
                        left: 8,
                        top: 8,
                        child: CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.black45,
                          child: AppIcon(
                            Icons.group_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        board.displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    if (canRenameTodoBoard(board.role))
                      IconButton(
                        tooltip: 'Переименовать доску',
                        onPressed: () => renameTodoBoard(
                          context,
                          board.id,
                          board.displayTitle,
                        ),
                        icon: AppIcon(
                          Icons.edit_outlined,
                          size: 17,
                          color: scheme.onSurfaceVariant,
                        ),
                      )
                    else
                      const SizedBox(height: 48),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TodoBoardForm extends StatefulWidget {
  const TodoBoardForm({super.key});

  @override
  State<TodoBoardForm> createState() => _TodoBoardFormState();
}

class _TodoBoardFormState extends State<TodoBoardForm> {
  final _title = TextEditingController();
  final _members = <int>{};
  bool _shared = false;
  bool _instant = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.todo.createBoard(
      TodoBoardDraft(
        title: _title.text.trim(),
        shared: _shared,
        memberIds: _members.toList(),
        addInstantly: _instant,
      ),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.add_rounded,
      caption: 'Список дел',
      title: 'Новая доска',
      onClose: () => Navigator.of(context).pop(),
    ),
    bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _title,
          autofocus: true,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: todoField(
            context,
            'Например, «Проекты по клиентам»',
          ).copyWith(labelText: 'Название доски'),
        ),
        const SizedBox(height: 14),
        AppSegmentedControl<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: false,
              icon: AppIcon(Icons.lock_outline_rounded, size: 18),
              label: Text('Личная'),
            ),
            ButtonSegment(
              value: true,
              icon: AppIcon(Icons.group_outlined, size: 18),
              label: Text('Общая'),
            ),
          ],
          selected: {_shared},
          onSelectionChanged: (v) => setState(() => _shared = v.first),
        ),
        const SizedBox(height: 8),
        const TodoHint(
          'Личная доска видна только вам. Общая — с выбранными '
          'пользователями (можно несколько).',
        ),
        if (_shared) ...[
          TodoSectionTitle(
            'Сотрудники',
            trailing: _members.isEmpty
                ? null
                : TodoHint('Выбрано: ${_members.length}'),
          ),
          TodoPeoplePicker(
            selected: _members,
            onToggle: (id) => setState(() {
              if (!_members.remove(id)) _members.add(id);
            }),
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _instant,
            onChanged: (v) => setState(() => _instant = v),
            title: const Text(
              'Добавить сразу (без приглашения)',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: const TodoHint(
              'Если выключено — участникам уйдёт приглашение.',
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          TodoHint(_error!, error: true),
        ],
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Создать доску',
      busy: _busy,
      onPrimary: _title.text.trim().isEmpty ? null : _submit,
    ),
  );
}
