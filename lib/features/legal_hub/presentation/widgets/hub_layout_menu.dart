import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/hub_layout.dart';
import '../../domain/hub_models.dart';
import '../bloc/hub_cubit.dart';

enum _FolderAction { rename, color, delete }

enum _ProjectAction { move, archive }

Future<void> _save(
  BuildContext context,
  Future<String?> Function() action,
) async {
  final error = await action();
  if (error != null && context.mounted) context.showAppMessage(error);
}

Future<String?> _askFolderName(BuildContext context, {String initial = ''}) =>
    showAppTextPromptSheet(
      context: context,
      title: initial.isEmpty ? 'Новая папка' : 'Название папки',
      caption: '',
      confirmLabel: initial.isEmpty ? 'Создать' : 'Сохранить',
      hint: 'Название папки',
      initialValue: initial,
      required: true,
      maxLength: hubFolderNameLimit,
    );

Future<HubFolder?> _newFolder(BuildContext context, HubCubit cubit) async {
  if (cubit.state.layout.folders.length >= hubFoldersLimit) {
    context.showAppMessage('Можно создать не больше $hubFoldersLimit папок');
    return null;
  }
  final name = (await _askFolderName(context))?.trim() ?? '';
  return name.isEmpty
      ? null
      : HubFolder(id: hubNewId('f', DateTime.now()), name: name);
}

Future<void> createHubFolder(BuildContext context, HubCubit cubit) async {
  final folder = await _newFolder(context, cubit);
  if (folder == null || !context.mounted) return;
  await _save(context, () => cubit.saveLayout(cubit.state.layout.add(folder)));
}

Future<void> showHubFolderMenu(
  BuildContext context,
  HubCubit cubit,
  HubFolder folder,
) async {
  final action = await showAppActionSheet<_FolderAction>(
    context: context,
    title: folder.name.isEmpty ? 'Папка' : folder.name,
    caption: '',
    icon: Icons.folder_outlined,
    actions: [
      const AppSheetActionItem(
        value: _FolderAction.rename,
        icon: Icons.edit_outlined,
        label: 'Переименовать',
      ),
      AppSheetActionItem(
        value: _FolderAction.color,
        icon: Icons.palette_outlined,
        label: 'Цвет папки',
        hint: folder.color.label,
      ),
      const AppSheetActionItem(
        value: _FolderAction.delete,
        icon: Icons.delete_outline_rounded,
        label: 'Удалить папку',
        hint: 'Проекты останутся в списке',
        danger: true,
      ),
    ],
  );
  if (action == null || !context.mounted) return;
  HubLayout next(HubLayout layout, HubFolder changed) =>
      layout.replace(changed);
  switch (action) {
    case _FolderAction.rename:
      final name = (await _askFolderName(
        context,
        initial: folder.name,
      ))?.trim();
      if (name == null || name.isEmpty || !context.mounted) return;
      await _save(
        context,
        () => cubit.saveLayout(
          next(cubit.state.layout, folder.copyWith(name: name)),
        ),
      );
    case _FolderAction.color:
      final color = await showAppActionSheet<HubFolderColor>(
        context: context,
        title: 'Цвет папки',
        caption: '',
        icon: Icons.palette_outlined,
        actions: [
          for (final color in HubFolderColor.values)
            AppSheetActionItem(
              value: color,
              icon: Icons.folder_outlined,
              label: color.label,
              selected: color == folder.color,
            ),
        ],
      );
      if (color == null || !context.mounted) return;
      await _save(
        context,
        () => cubit.saveLayout(
          next(cubit.state.layout, folder.copyWith(color: color)),
        ),
      );
    case _FolderAction.delete:
      final ok = await showAppConfirmSheet(
        context: context,
        title: 'Удалить папку?',
        message:
            'Папка «${folder.name}» пропадёт и на сайте. Проекты и задачи '
            'останутся.',
        confirmLabel: 'Удалить',
        icon: Icons.delete_outline_rounded,
        danger: true,
      );
      if (!ok || !context.mounted) return;
      await _save(
        context,
        () => cubit.saveLayout(cubit.state.layout.remove(folder.id)),
      );
  }
}

Future<void> showHubProjectMenu(
  BuildContext context,
  HubCubit cubit,
  HubProject project,
) async {
  final layout = cubit.state.layout;
  final current = layout.folderOf(project.id);
  final archived = layout.archived.contains(project.id);
  final action = await showAppActionSheet<_ProjectAction>(
    context: context,
    title: project.name,
    caption: '',
    icon: Icons.work_outline_rounded,
    actions: [
      AppSheetActionItem(
        value: _ProjectAction.move,
        icon: Icons.drive_file_move_outlined,
        label: 'Переместить в папку',
        hint: current == null ? 'Без папки' : current.name,
      ),
      AppSheetActionItem(
        value: _ProjectAction.archive,
        icon: archived ? Icons.unarchive_outlined : Icons.archive_outlined,
        label: archived ? 'Вернуть из архива' : 'В архив',
        hint: 'Меняется только у вас',
      ),
    ],
  );
  if (action == null || !context.mounted) return;
  if (action == _ProjectAction.archive) {
    await _save(
      context,
      () => cubit.saveLayout(cubit.state.layout.archive(project.id, !archived)),
    );
    return;
  }
  const none = '';
  const create = '+';
  final target = await showAppActionSheet<String>(
    context: context,
    title: 'Переместить в папку',
    caption: '',
    icon: Icons.drive_file_move_outlined,
    actions: [
      for (final folder in layout.folders)
        AppSheetActionItem(
          value: folder.id,
          icon: Icons.folder_outlined,
          label: folder.name.isEmpty ? 'Папка' : folder.name,
          selected: folder.id == current?.id,
        ),
      AppSheetActionItem(
        value: none,
        icon: Icons.folder_off_outlined,
        label: 'Без папки',
        selected: current == null,
      ),
      const AppSheetActionItem(
        value: create,
        icon: Icons.create_new_folder_outlined,
        label: 'Новая папка',
        separated: true,
      ),
    ],
  );
  if (target == null || !context.mounted) return;
  if (target == create) {
    final folder = await _newFolder(context, cubit);
    if (folder == null || !context.mounted) return;
    await _save(
      context,
      () => cubit.saveLayout(
        cubit.state.layout.add(folder).move(project.id, folder.id),
      ),
    );
    return;
  }
  await _save(
    context,
    () => cubit.saveLayout(
      cubit.state.layout.move(project.id, target == none ? null : target),
    ),
  );
}

Future<void> editHubColumns(BuildContext context, HubCubit cubit) async {
  final columns = await showAppSheet<List<HubColumn>>(
    context: context,
    expand: true,
    builder: (_) => HubColumnsSheet(columns: cubit.state.columns),
  );
  if (columns == null || !context.mounted) return;
  await _save(context, () => cubit.saveColumns(columns));
}

class HubColumnsSheet extends StatefulWidget {
  const HubColumnsSheet({super.key, required this.columns});

  final List<HubColumn> columns;

  @override
  State<HubColumnsSheet> createState() => _HubColumnsSheetState();
}

class _HubColumnsSheetState extends State<HubColumnsSheet> {
  late List<HubColumn> _columns = widget.columns;

  Future<void> _add() async {
    final name = (await showAppTextPromptSheet(
      context: context,
      title: 'Новая колонка',
      caption: '',
      confirmLabel: 'Добавить',
      hint: 'Название колонки',
      required: true,
      maxLength: hubColumnNameLimit,
    ))?.trim();
    if (name == null || name.isEmpty || !mounted) return;
    setState(
      () => _columns = [
        ..._columns,
        (id: hubNewId('c', DateTime.now()), label: name),
      ],
    );
  }

  void _move(int from, int to) => setState(() {
    final next = [..._columns];
    final column = next.removeAt(from);
    next.insert(to, column);
    _columns = next;
  });

  @override
  Widget build(BuildContext context) {
    final full =
        _columns.where(isHubCustomColumn).length >= hubCustomColumnsLimit;
    return AppSheetLayout(
      scrollable: false,
      bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      header: const AppSheetHeader(
        icon: Icons.view_kanban_outlined,
        title: 'Колонки доски',
        subtitle: 'Порядок меняется только у вас, в том числе на сайте',
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: full ? null : _add,
              icon: const AppIcon(Icons.add_rounded, size: 18),
              label: const Text('Добавить колонку'),
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              buildDefaultDragHandles: false,
              itemCount: _columns.length,
              onReorderItem: _move,
              itemBuilder: (context, index) {
                final column = _columns[index];
                return ListTile(
                  key: ValueKey('hub-column-${column.id}'),
                  contentPadding: const EdgeInsets.only(left: 4),
                  title: Text(
                    column.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isHubCustomColumn(column))
                        IconButton(
                          tooltip: 'Удалить колонку',
                          onPressed: () => setState(
                            () => _columns = [
                              for (final row in _columns)
                                if (row.id != column.id) row,
                            ],
                          ),
                          icon: const AppIcon(
                            Icons.delete_outline_rounded,
                            size: 20,
                          ),
                        ),
                      ReorderableDragStartListener(
                        index: index,
                        child: Semantics(
                          label: 'Переместить',
                          child: const SizedBox.square(
                            dimension: 44,
                            child: Center(
                              child: AppIcon(
                                Icons.drag_handle_rounded,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Сохранить',
        onPrimary: () => Navigator.pop(context, _columns),
        secondaryLabel: 'Отмена',
      ),
    );
  }
}
