import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../bloc/disk_cubit.dart';
import '../bloc/uploads_cubit.dart';
import '../files_ui.dart';
import '../pages/deleted_files_page.dart';
import '../pages/file_viewer_page.dart';
import 'disk_access_sheet.dart';
import 'uploads_bar.dart';

enum _Do {
  open,
  place,
  download,
  rename,
  move,
  copy,
  hide,
  remove,
  select,
  access,
  folder,
  upload,
  sort,
  hidden,
  all,
  deleted,
}

class DiskTab extends StatefulWidget {
  const DiskTab({super.key, required this.env, required this.canSeeDeleted});

  final FilesEnv env;
  final bool canSeeDeleted;

  @override
  State<DiskTab> createState() => _DiskTabState();
}

class _DiskTabState extends State<DiskTab> {
  late final _search = TextEditingController(text: _cubit.state.query);

  DiskCubit get _cubit => context.read();
  FilesEnv get _env => widget.env;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  FileRef _ref(DiskItem item) =>
      FileRef(id: item.id, name: item.name, size: item.size);

  void _open(DiskItem item) {
    if (_cubit.state.selected.isNotEmpty) {
      _cubit.toggle(item);
    } else if (item.folder) {
      _cubit.open(item.id);
    } else {
      openFile(context, _env, _ref(item));
    }
  }

  void _back() {
    if (_cubit.state.selected.isNotEmpty) {
      _cubit.clearSelection();
    } else if (_cubit.state.searching) {
      _cubit.search('');
    } else {
      _cubit.up();
    }
  }

  Future<void> _add(DiskState state) async {
    final action = await showAppActionSheet<_Do>(
      context: context,
      title: 'Добавить',
      caption: state.view.title,
      icon: Icons.add_rounded,
      actions: const [
        AppSheetActionItem(
          value: _Do.upload,
          icon: Icons.upload_file_rounded,
          label: 'Загрузить файлы',
        ),
        AppSheetActionItem(
          value: _Do.folder,
          icon: Icons.create_new_folder_outlined,
          label: 'Новая папка',
        ),
      ],
    );
    if (!mounted) return;
    if (action == _Do.upload) {
      await uploadFiles(
        context,
        _env,
        UploadTarget(folderId: state.view.folderId),
        place: crumbsLabel(state.view.path),
      );
    } else if (action == _Do.folder) {
      await _createFolder(state.view.folderId);
    }
  }

  Future<void> _createFolder(String? parentId) async {
    final name = await askFileName(
      context,
      title: 'Новая папка',
      message:
          'Несколько уровней сразу — через «/», например: Клиент/2026/Договоры',
      confirmLabel: 'Создать',
      path: true,
    );
    if (name == null || !mounted) return;
    await filesAct(
      context,
      _cubit.run(() => _env.disk.createFolder(name, parentId)),
      'Папка создана',
    );
  }

  Future<void> _more(DiskState state) async {
    final action = await showAppActionSheet<_Do>(
      context: context,
      title: state.view.title,
      caption: 'Диск',
      icon: Icons.storage_outlined,
      actions: [
        AppSheetActionItem(
          value: _Do.sort,
          icon: Icons.sort_rounded,
          label: 'Сортировка',
          hint: state.sort.label,
        ),
        const AppSheetActionItem(
          value: _Do.all,
          icon: Icons.done_all_rounded,
          label: 'Выделить всё',
        ),
        AppSheetActionItem(
          value: _Do.hidden,
          icon: Icons.visibility_outlined,
          label: 'Скрытые элементы',
          hint: state.hidden ? 'Показываются' : 'Не показываются',
          selected: state.hidden,
        ),
        if (state.view.level.canManage)
          const AppSheetActionItem(
            value: _Do.access,
            icon: Icons.lock_person_outlined,
            label: 'Доступ к папке',
          ),
        if (widget.canSeeDeleted)
          const AppSheetActionItem(
            value: _Do.deleted,
            icon: Icons.restore_rounded,
            label: 'Удалённые файлы',
          ),
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _Do.sort:
        final sort = await showAppActionSheet<FileSort>(
          context: context,
          title: 'Сортировка',
          icon: Icons.sort_rounded,
          actions: sortActions(state.sort, descending: state.descending),
        );
        if (sort != null && mounted) _cubit.order(sort);
      case _Do.all:
        _cubit.selectAll();
      case _Do.hidden:
        await _cubit.showHidden(!state.hidden);
      case _Do.access:
        await _access(state.view.folderId, state.view.title);
      case _Do.deleted:
        final cubit = _cubit;
        await Navigator.of(context, rootNavigator: true).push<void>(
          MaterialPageRoute(builder: (_) => DeletedFilesPage(env: _env)),
        );
        await cubit.refresh();
      case _:
        break;
    }
  }

  Future<void> _access(String? folderId, String name) => showAppSheet<void>(
    context: context,
    expand: true,
    builder: (_) =>
        DiskAccessSheet(repository: _env.disk, folderId: folderId, name: name),
  );

  Future<void> _menu(DiskItem item, DiskState state) async {
    final edit = state.view.level.canEdit;
    final action = await showAppActionSheet<_Do>(
      context: context,
      title: item.name,
      caption: item.folder ? 'Папка' : item.kind.label,
      icon: item.folder ? Icons.folder_outlined : fileKindIcon(item.kind),
      actions: [
        const AppSheetActionItem(
          value: _Do.open,
          icon: Icons.visibility_outlined,
          label: 'Открыть',
        ),
        if (state.searching)
          const AppSheetActionItem(
            value: _Do.place,
            icon: Icons.folder_open_rounded,
            label: 'Открыть расположение',
          ),
        AppSheetActionItem(
          value: _Do.download,
          icon: Icons.download_rounded,
          label: item.folder ? 'Скачать ZIP' : 'Скачать',
        ),
        if (edit)
          const AppSheetActionItem(
            value: _Do.rename,
            icon: Icons.edit_outlined,
            label: 'Переименовать',
          ),
        if (edit)
          const AppSheetActionItem(
            value: _Do.move,
            icon: Icons.drive_file_move_outlined,
            label: 'Переместить',
          ),
        const AppSheetActionItem(
          value: _Do.copy,
          icon: Icons.copy_rounded,
          label: 'Копировать',
        ),
        if (item.folder && state.view.level.canManage)
          const AppSheetActionItem(
            value: _Do.access,
            icon: Icons.lock_person_outlined,
            label: 'Доступ к папке',
          ),
        if (edit)
          AppSheetActionItem(
            value: _Do.hide,
            icon: item.hidden
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            label: item.hidden ? 'Показать' : 'Скрыть',
          ),
        const AppSheetActionItem(
          value: _Do.select,
          icon: Icons.check_circle_outline_rounded,
          label: 'Выбрать',
        ),
        if (edit)
          const AppSheetActionItem(
            value: _Do.remove,
            icon: Icons.delete_outline_rounded,
            label: 'Удалить',
            danger: true,
          ),
      ],
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _Do.open:
        _open(item);
      case _Do.place:
        _search.clear();
        await _cubit.open(item.parentId);
      case _Do.select:
        _cubit.toggle(item);
      case _Do.access:
        await _access(item.id, item.name);
      case _Do.rename:
        await _rename(item);
      case _:
        await _apply(action, [item]);
    }
  }

  Future<void> _rename(DiskItem item) async {
    final name = await askFileName(
      context,
      title: 'Переименовать',
      initial: item.name,
    );
    if (name == null || !mounted) return;
    await filesAct(
      context,
      _cubit.run(() => _env.disk.rename(item, name)),
      'Переименовано',
    );
  }

  Future<void> _apply(_Do action, List<DiskItem> items) async {
    if (items.isEmpty) return;
    switch (action) {
      case _Do.download:
        await _download(items);
      case _Do.move || _Do.copy:
        await _transfer(items, copy: action == _Do.copy);
      case _Do.hide:
        final hidden = !items.every((item) => item.hidden);
        await filesAct(
          context,
          _cubit.run(() => _env.disk.hide(items, hidden: hidden)),
          '${hidden ? 'Скрыто' : 'Снова видно'}: ${items.length}',
        );
      case _Do.remove:
        await _remove(items);
      case _:
        break;
    }
  }

  Future<void> _download(List<DiskItem> items) async {
    if (items.length == 1 && !items.single.folder) {
      _cubit.clearSelection();
      return downloadFile(context, _env, _ref(items.single));
    }
    final name = items.length == 1
        ? items.single.name
        : _cubit.state.view.title;
    try {
      final link = await _env.disk.zip(items, name);
      if (!mounted) return;
      _cubit.clearSelection();
      await openFileLink(context, _env, link.uri);
    } catch (e) {
      if (mounted) context.showAppMessage(userErrorText(e));
    }
  }

  Future<void> _transfer(List<DiskItem> items, {required bool copy}) async {
    final List<FolderNode> folders;
    try {
      folders = await _env.disk.tree(hidden: _cubit.state.hidden);
    } catch (e) {
      if (mounted) context.showAppMessage(userErrorText(e));
      return;
    }
    if (!mounted) return;
    final place = await pickFolderPlace(
      context,
      folderPlaces(
        folders,
        root: 'Диск',
        without: {
          for (final item in items)
            if (item.folder) item.id,
        },
      ),
      title: copy ? 'Копировать в…' : 'Переместить в…',
    );
    if (place == null || !mounted) return;
    await filesAct(
      context,
      _cubit.run(() => _env.disk.transfer(items, place.id, copy: copy)),
      '${copy ? 'Скопировано' : 'Перемещено'}: ${items.length}',
    );
  }

  Future<void> _remove(List<DiskItem> items) async {
    final single = items.length == 1 ? items.single : null;
    final sure = await showAppConfirmSheet(
      context: context,
      title: 'Удалить?',
      message: [
        if (single == null)
          'Выбранные элементы (${items.length}) со всем содержимым.'
        else if (single.folder)
          'Папка «${single.name}» со всем содержимым.'
        else
          'Файл «${single.name}».',
        'Файлы останутся в архиве удалённого — администратор сможет их вернуть.',
      ].join(' '),
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!sure || !mounted) return;
    await filesAct(
      context,
      _cubit.run(() => _env.disk.remove(items)),
      'Удалено: ${items.length}',
    );
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<UploadsCubit, UploadsState>(
        bloc: _env.queue,
        listenWhen: (before, now) => now.finishedSince(
          before,
          (target) => target.sameFolder(null, _cubit.state.view.folderId),
        ),
        listener: (_, _) => _cubit.refresh(),
        child: BlocConsumer<DiskCubit, DiskState>(
          listenWhen: (before, now) => before.query != now.query,
          listener: (_, state) {
            if (_search.text != state.query) _search.text = state.query;
          },
          builder: (context, state) => PopScope(
            canPop:
                state.view.path.isEmpty &&
                state.selected.isEmpty &&
                !state.searching,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _back();
            },
            child: _body(context, state),
          ),
        ),
      );

  Widget _body(BuildContext context, DiskState state) {
    final items = state.items;
    final chosen = state.chosen;
    final edit = state.view.level.canEdit;
    return Column(
      children: [
        PageGutter(
          child: Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: _search,
                  hint: 'Поиск в «${state.view.title}»',
                  onChanged: _cubit.search,
                ),
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.more_horiz_rounded,
                tooltip: 'Действия с папкой',
                onPressed: () => _more(state),
              ),
              if (edit) ...[
                const SizedBox(width: 8),
                AppToolButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Добавить',
                  filled: true,
                  busy: state.busy,
                  onPressed: () => _add(state),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        if (chosen.isEmpty)
          CrumbBar(root: 'Диск', path: state.view.path, onOpen: _cubit.open)
        else
          _selection(chosen, edit: edit),
        const SizedBox(height: 6),
        UploadsBar(queue: _env.queue),
        Expanded(
          child: FilesList(
            loading: state.loading,
            error: state.error,
            onRefresh: _cubit.refresh,
            count: items.length,
            header: [
              if (!edit && !state.loading && state.error == null)
                const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: AppHint('У вас доступ только на просмотр этой папки.'),
                ),
              if (state.searching && state.found != null && items.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: AppHint(
                    state.found!.truncated
                        ? 'Показаны первые ${items.length} — уточните запрос'
                        : 'Найдено: ${items.length}',
                  ),
                ),
            ],
            empty: state.searching
                ? const AppEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Ничего не найдено',
                    text: 'Попробуйте другое название',
                  )
                : AppEmptyState(
                    icon: Icons.folder_open_rounded,
                    title: 'Папка пуста',
                    text: edit
                        ? 'Нажмите «+», чтобы загрузить файлы или создать папку'
                        : null,
                  ),
            builder: (context, index) => _row(items[index], state),
          ),
        ),
      ],
    );
  }

  Widget _selection(List<DiskItem> chosen, {required bool edit}) => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: PageInsets.horizontal(context),
      children: [
        RowButton(
          icon: Icons.close_rounded,
          tooltip: 'Снять выделение',
          onPressed: _cubit.clearSelection,
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              'Выбрано: ${chosen.length}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        for (final (action, icon, label, needsEdit) in const [
          (_Do.download, Icons.download_rounded, 'Скачать', false),
          (_Do.move, Icons.drive_file_move_outlined, 'Переместить', true),
          (_Do.copy, Icons.copy_rounded, 'Копировать', false),
          (_Do.hide, Icons.visibility_off_outlined, 'Скрыть', true),
          (_Do.remove, Icons.delete_outline_rounded, 'Удалить', true),
        ])
          if (edit || !needsEdit)
            RowButton(
              icon: icon,
              tooltip: action == _Do.hide && chosen.every((item) => item.hidden)
                  ? 'Показать'
                  : label,
              onPressed: () => _apply(action, chosen),
            ),
      ],
    ),
  );

  Widget _row(DiskItem item, DiskState state) => FileRow(
    key: ValueKey('disk-${item.id}'),
    leading: FileBadge(
      kind: item.folder ? null : item.kind,
      selected: state.selected.isEmpty
          ? null
          : state.selected.contains(item.id),
    ),
    title: item.name,
    subtitle: [
      if (state.searching) crumbsLabel(item.path),
      joinFacts([
        if (!item.folder)
          fileSizeLabel(item.size)
        else if (item.count case final count?)
          count == 0 ? 'Пустая папка' : 'Элементов: $count',
        fileDate(item.updatedAt),
      ]),
    ].where((line) => line.isNotEmpty).join('\n'),
    tags: [
      if (item.hidden)
        const AppTag(
          label: 'Скрыт',
          color: filesGray,
          icon: Icons.visibility_off_outlined,
        ),
    ],
    faded: item.hidden,
    selected: state.selected.contains(item.id),
    onTap: () => _open(item),
    onLongPress: () => _cubit.toggle(item),
    trailing: state.selected.isEmpty
        ? RowButton(
            icon: Icons.more_vert_rounded,
            tooltip: 'Действия: ${item.name}',
            onPressed: () => _menu(item, state),
          )
        : null,
  );
}
