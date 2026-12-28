import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_admin_logic.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';
import '../admin/admin_parts.dart';
import '../admin/duplicates_page.dart';
import '../admin/folder_access_page.dart';
import '../admin/matter_security_page.dart';
import '../bloc/matter_cubit.dart';
import '../bloc/uploads_cubit.dart';
import '../files_ui.dart';
import '../widgets/doc_filter_sheet.dart';
import '../widgets/uploads_bar.dart';
import 'doc_page.dart';
import 'file_viewer_page.dart';

Future<void> openMatter(
  BuildContext context,
  FilesEnv env, {
  required String matterId,
  required FilesViewer viewer,
  String? folderId,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute(
    builder: (_) => BlocProvider(
      create: (_) => MatterCubit(
        repository: env.matters,
        matterId: matterId,
        folderId: folderId,
      )..refresh(),
      child: MatterPage(env: env, viewer: viewer),
    ),
  ),
);

enum _Do { upload, create, rename, move, favorite, remove, access }

class MatterPage extends StatefulWidget {
  const MatterPage({super.key, required this.env, required this.viewer});

  final FilesEnv env;
  final FilesViewer viewer;

  @override
  State<MatterPage> createState() => _MatterPageState();
}

class _MatterPageState extends State<MatterPage> {
  final _search = TextEditingController();

  MatterCubit get _cubit => context.read();
  FilesEnv get _env => widget.env;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _favorite(FavoriteKind kind, String id, {required bool on}) =>
      filesAct(
        context,
        _cubit.run(
          () => _env.matters.favorite(
            kind,
            id,
            matterId: _cubit.matterId,
            on: on,
          ),
        ),
      );

  Future<void> _add(MatterView view) async {
    final action = await showAppActionSheet<_Do>(
      context: context,
      title: 'Добавить',
      caption: view.path.isEmpty ? view.matter.name : view.path.last.name,
      icon: Icons.add_rounded,
      actions: const [
        AppSheetActionItem(
          value: _Do.upload,
          icon: Icons.upload_file_rounded,
          label: 'Загрузить документы',
        ),
        AppSheetActionItem(
          value: _Do.create,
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
        UploadTarget(matterId: view.matter.id, folderId: view.folderId),
        place: crumbsLabel(view.path, root: view.matter.name),
      );
    } else if (action == _Do.create) {
      final name = await askFileName(
        context,
        title: 'Новая папка',
        confirmLabel: 'Создать',
      );
      if (name == null || !mounted) return;
      await filesAct(
        context,
        _cubit.run(
          () => _env.matters.createFolder(view.matter.id, name, view.folderId),
        ),
        'Папка создана',
      );
    }
  }

  Future<void> _sort(MatterState state) async {
    final sort = await showAppActionSheet<FileSort>(
      context: context,
      title: 'Сортировка',
      icon: Icons.sort_rounded,
      actions: sortActions(state.sort, descending: state.descending),
    );
    if (sort != null && mounted) _cubit.order(sort);
  }

  Future<void> _folderMenu(FolderNode folder, MatterView view) async {
    final edit = view.matter.level.canEdit && folder.level != FileLevel.read;
    final action = await showAppActionSheet<_Do>(
      context: context,
      title: folder.name,
      caption: 'Папка',
      icon: Icons.folder_outlined,
      actions: [
        AppSheetActionItem(
          value: _Do.favorite,
          icon: folder.favorite
              ? Icons.star_rounded
              : Icons.star_border_rounded,
          label: folder.favorite ? 'Убрать из избранного' : 'В избранное',
        ),
        if (view.matter.level.canManage)
          const AppSheetActionItem(
            value: _Do.access,
            icon: Icons.lock_person_outlined,
            label: 'Доступ к папке',
          ),
        if (edit) ...const [
          AppSheetActionItem(
            value: _Do.rename,
            icon: Icons.edit_outlined,
            label: 'Переименовать',
          ),
          AppSheetActionItem(
            value: _Do.move,
            icon: Icons.drive_file_move_outlined,
            label: 'Переместить',
          ),
          AppSheetActionItem(
            value: _Do.remove,
            icon: Icons.delete_outline_rounded,
            label: 'В корзину',
            danger: true,
          ),
        ],
      ],
    );
    if (!mounted) return;
    switch (action) {
      case _Do.favorite:
        await _favorite(FavoriteKind.folder, folder.id, on: !folder.favorite);
      case _Do.access:
        await _folderAccess(folder.id, folder.name);
      case _Do.rename:
        final name = await askFileName(
          context,
          title: 'Переименовать папку',
          initial: folder.name,
        );
        if (name == null || !mounted) return;
        await filesAct(
          context,
          _cubit.run(() => _env.matters.renameFolder(folder.id, name)),
          'Переименовано',
        );
      case _Do.move:
        final place = await pickFolderPlace(
          context,
          folderPlaces(view.folders, root: 'Корень дела', without: {folder.id}),
          title: 'Переместить в…',
        );
        if (place == null || place.id == folder.parentId || !mounted) return;
        await filesAct(
          context,
          _cubit.run(() => _env.matters.moveFolder(folder.id, place.id)),
          'Папка перемещена',
        );
      case _Do.remove:
        final sure = await showAppConfirmSheet(
          context: context,
          title: 'В корзину?',
          message: 'Папка «${folder.name}» со всем содержимым.',
          confirmLabel: 'В корзину',
          icon: Icons.delete_outline_rounded,
          danger: true,
        );
        if (!sure || !mounted) return;
        await filesAct(
          context,
          _cubit.run(() => _env.matters.deleteFolder(folder.id)),
          'Папка в корзине',
        );
      case _:
        break;
    }
  }

  Future<void> _folderAccess(String id, String name) async {
    await openFilesPage(
      context,
      FolderAccessPage(env: _env, folderId: id, title: name),
    );
    await _cubit.refresh();
  }

  Future<void> _organize(MatterView view) async {
    MailOrganized? result;
    final done = await filesAct(
      context,
      _cubit.run(() async {
        result = await _env.admin.organizeMail(view.matter.id, view.folderId!);
      }),
    );
    if (!done || !mounted) return;
    context.showAppMessage(
      result!.moved > 0
          ? 'Разложено писем: ${result!.moved}. Папки: '
                '${result!.folders.join(', ')}'
          : 'Все письма уже разложены',
    );
  }

  Future<void> _tools(MatterView view) async {
    final matter = view.matter;
    final folder = view.path.lastOrNull;
    final action = await showAppActionSheet<int>(
      context: context,
      title: matter.name,
      caption: 'Дело',
      icon: Icons.work_outline_rounded,
      actions: [
        const AppSheetActionItem(
          value: 0,
          icon: Icons.copy_all_rounded,
          label: 'Дубликаты',
          hint: 'Одинаковые файлы и письма',
        ),
        if (canOrganizeMail(view))
          const AppSheetActionItem(
            value: 1,
            icon: Icons.drive_file_move_outlined,
            label: 'Разложить по сотрудникам',
            hint: 'Письма разойдутся по подпапкам тех, кто их сохранил',
          ),
        if (matter.level.canManage) ...[
          if (folder != null)
            AppSheetActionItem(
              value: 2,
              icon: Icons.lock_person_outlined,
              label: 'Доступ к папке «${folder.name}»',
            ),
          const AppSheetActionItem(
            value: 3,
            icon: Icons.shield_outlined,
            label: 'Безопасность дела',
          ),
        ],
      ],
    );
    if (!mounted) return;
    switch (action) {
      case 0:
        await openFilesPage(
          context,
          DuplicatesPage(
            env: _env,
            matterId: matter.id,
            editable: matter.level.canEdit,
            onOpen: (doc) =>
                openDocument(context, _env, doc, viewer: widget.viewer),
          ),
        );
        await _cubit.refresh();
      case 1:
        await _organize(view);
      case 2:
        await _folderAccess(folder!.id, folder.name);
      case 3:
        await openFilesPage(
          context,
          MatterSecurityPage(
            env: _env,
            matterId: matter.id,
            title: matter.name,
          ),
        );
        await _cubit.refresh();
    }
  }

  Future<void> _filter(MatterState state) async {
    final filter = await showAppSheet<DocFilter>(
      context: context,
      builder: (_) => DocFilterSheet(
        filter: state.filter,
        documents: state.view?.documents ?? const [],
      ),
    );
    if (filter != null && mounted) _cubit.filter(filter);
  }

  Future<void> _document(MatterDoc doc) async {
    final cubit = _cubit;
    final changed = await openDocument(
      context,
      _env,
      doc,
      viewer: widget.viewer,
    );
    if (changed) await cubit.refresh();
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<UploadsCubit, UploadsState>(
        bloc: _env.queue,
        listenWhen: (before, now) => now.finishedSince(
          before,
          (target) =>
              target.sameFolder(_cubit.matterId, _cubit.state.view?.folderId),
        ),
        listener: (_, _) => _cubit.refresh(),
        child: BlocConsumer<MatterCubit, MatterState>(
          listenWhen: (before, now) => before.query != now.query,
          listener: (_, state) {
            if (_search.text != state.query) _search.text = state.query;
          },
          builder: (context, state) {
            final view = state.view;
            final matter = view?.matter;
            return PopScope(
              canPop: view == null || view.path.isEmpty,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) _cubit.up();
              },
              child: Scaffold(
                appBar: AppBar(
                  title: Text(matter?.name ?? 'Дело'),
                  leading: BackButton(onPressed: () => Navigator.pop(context)),
                  actions: [
                    if (matter != null)
                      IconButton(
                        tooltip: matter.favorite
                            ? 'Убрать из избранного'
                            : 'В избранное',
                        onPressed: () => _favorite(
                          FavoriteKind.matter,
                          matter.id,
                          on: !matter.favorite,
                        ),
                        icon: AppIcon(
                          matter.favorite
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: matter.favorite ? filesFolder : null,
                        ),
                      ),
                    if (view != null)
                      IconButton(
                        tooltip: 'Ещё',
                        onPressed: () => _tools(view),
                        icon: const AppIcon(Icons.more_horiz_rounded),
                      ),
                  ],
                ),
                body: SafeArea(
                  top: false,
                  child: ResponsivePageBody(
                    edgeToEdge: true,
                    child: Builder(builder: (context) => _body(context, state)),
                  ),
                ),
              ),
            );
          },
        ),
      );

  Widget _body(BuildContext context, MatterState state) {
    final view = state.view;
    final folders = state.folders;
    final documents = state.documents;
    final edit = view?.matter.level.canEdit ?? false;
    return Column(
      children: [
        const SizedBox(height: 10),
        PageGutter(
          child: Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: _search,
                  hint: 'Найти в папке',
                  onChanged: _cubit.search,
                ),
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.filter_list_rounded,
                tooltip: 'Фильтры',
                badge: state.filter.count,
                onPressed: () => _filter(state),
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.sort_rounded,
                tooltip: 'Сортировка',
                onPressed: () => _sort(state),
              ),
              if (edit) ...[
                const SizedBox(width: 8),
                AppToolButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Добавить',
                  filled: true,
                  busy: state.busy,
                  onPressed: () => _add(view!),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        CrumbBar(
          root: 'Корень дела',
          path: view?.path ?? const [],
          onOpen: _cubit.open,
        ),
        const SizedBox(height: 6),
        UploadsBar(queue: _env.queue),
        Expanded(
          child: FilesList(
            loading: state.loading,
            error: state.error,
            onRefresh: _cubit.refresh,
            count: folders.length + documents.length,
            header: [
              if (view != null && state.filter.count > 0)
                Row(
                  children: [
                    Expanded(
                      child: AppHint(
                        'Показано ${documents.length} из '
                        '${view.documents.length}',
                      ),
                    ),
                    TextButton(
                      onPressed: () => _cubit.filter(const DocFilter()),
                      child: const Text('Сбросить фильтры'),
                    ),
                  ],
                ),
              if (view != null && !edit)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: AppHint(
                    view.matter.closed
                        ? 'Дело закрыто — документы доступны только для просмотра.'
                        : 'У вас доступ только на просмотр этого дела.',
                  ),
                ),
            ],
            empty: state.query.trim().isNotEmpty || state.filter.count > 0
                ? const AppEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Ничего не найдено',
                  )
                : const AppEmptyState(
                    icon: Icons.folder_open_rounded,
                    title: 'Эта папка пуста',
                  ),
            builder: (context, index) {
              if (index >= folders.length) {
                final doc = documents[index - folders.length];
                return DocRow(
                  key: ValueKey('doc-${doc.id}'),
                  doc: doc,
                  onOpen: () => _document(doc),
                  onPreview: () => openFile(
                    context,
                    _env,
                    docRef(doc, save: view!.matter.level.canManage, keep: edit),
                  ),
                );
              }
              final folder = folders[index];
              return FileRow(
                key: ValueKey('folder-${folder.id}'),
                leading: const FileBadge(),
                title: folder.name,
                subtitle: folder.documents == 0
                    ? ''
                    : 'Документов: ${folder.documents}',
                onTap: () => _cubit.open(folder.id),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (folder.special)
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: AppIcon(
                          Icons.lock_person_outlined,
                          size: 17,
                          color: filesBlue,
                        ),
                      ),
                    if (folder.favorite)
                      const AppIcon(
                        Icons.star_rounded,
                        size: 18,
                        color: filesFolder,
                      ),
                    RowButton(
                      icon: Icons.more_vert_rounded,
                      tooltip: 'Действия: ${folder.name}',
                      onPressed: () => _folderMenu(folder, view!),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
