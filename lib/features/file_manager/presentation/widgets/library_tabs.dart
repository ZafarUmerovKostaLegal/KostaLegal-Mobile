import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/parallel.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'matters_tab.dart';

typedef Library = ({FilesFavorites favorites, List<MatterDoc> recent});
typedef RequestsCubit = FilesLoadCubit<List<AccessRequest>>;
typedef RequestsState = FilesLoadState<List<AccessRequest>>;

class FavoritesTab extends StatefulWidget {
  const FavoritesTab({
    super.key,
    required this.env,
    required this.onMatter,
    required this.onDocument,
    required this.onPreview,
  });

  final FilesEnv env;
  final Future<void> Function(String matterId, String? folderId) onMatter;
  final Future<void> Function(MatterDoc doc) onDocument;
  final ValueChanged<MatterDoc> onPreview;

  @override
  State<FavoritesTab> createState() => _FavoritesTabState();
}

class _FavoritesTabState extends State<FavoritesTab> {
  late final _cubit = FilesLoadCubit<Library>(_fetch)..load();

  Future<Library> _fetch() async {
    final (favorites, recent) = await unwrapParallel(
      (widget.env.matters.favorites(), widget.env.matters.recent()).wait,
    );
    return (favorites: favorites, recent: recent);
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _then(Future<void> opened) async {
    await opened;
    await _cubit.load();
  }

  Widget _doc(MatterDoc doc) => DocRow(
    doc: doc,
    showMatter: true,
    onOpen: () => _then(widget.onDocument(doc)),
    onPreview: () => widget.onPreview(doc),
  );

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<FilesLoadCubit<Library>, FilesLoadState<Library>>(
        bloc: _cubit,
        builder: (context, state) {
          final favorites = state.data?.favorites ?? const FilesFavorites();
          final recent = state.data?.recent ?? const <MatterDoc>[];
          final rows = [
            if (state.data != null) const AppSectionTitle('Избранное'),
            if (state.data != null && favorites.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: AppHint(
                  'Добавляйте дела, папки и документы в избранное звёздочкой',
                ),
              ),
            for (final matter in favorites.matters)
              MatterRow(
                matter: matter,
                onTap: () => _then(widget.onMatter(matter.id, null)),
              ),
            for (final folder in favorites.folders)
              FileRow(
                leading: const FileBadge(),
                title: folder.name,
                subtitle: folder.matterName,
                onTap: () => _then(widget.onMatter(folder.matterId, folder.id)),
              ),
            ...favorites.documents.map(_doc),
            if (recent.isNotEmpty) ...[
              const SizedBox(height: 14),
              const AppSectionTitle('Недавние документы'),
              ...recent.map(_doc),
            ],
          ];
          return FilesList(
            loading: state.loading,
            error: state.error,
            onRefresh: _cubit.load,
            count: rows.length,
            empty: const SizedBox.shrink(),
            builder: (_, index) => rows[index],
          );
        },
      );
}

class TrashTab extends StatefulWidget {
  const TrashTab({super.key, required this.env, required this.superAdmin});

  final FilesEnv env;
  final bool superAdmin;

  @override
  State<TrashTab> createState() => _TrashTabState();
}

class _TrashTabState extends State<TrashTab> {
  bool _archived = false;
  late final _cubit = FilesLoadCubit<List<TrashItem>>(
    () => widget.env.matters.trash(archived: _archived),
  )..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _restore(TrashItem item) => filesAct(
    context,
    _cubit.run(() => widget.env.matters.restoreTrash(item)),
    'Восстановлено: ${item.name}',
  );

  Future<void> _purge(TrashItem item) async {
    final sure = await showAppConfirmSheet(
      context: context,
      title: 'Убрать из корзины?',
      message:
          '«${item.name}» сохранится в архиве, и главный администратор сможет '
          'его восстановить.',
      confirmLabel: 'Убрать',
      icon: Icons.delete_outline_rounded,
      danger: true,
    );
    if (!sure || !mounted) return;
    await filesAct(
      context,
      _cubit.run(() => widget.env.matters.purgeTrash(item)),
      'Убрано из корзины',
    );
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<
        FilesLoadCubit<List<TrashItem>>,
        FilesLoadState<List<TrashItem>>
      >(
        bloc: _cubit,
        builder: (context, state) {
          final items = state.data ?? const <TrashItem>[];
          return FilesList(
            loading: state.loading,
            error: state.error,
            onRefresh: _cubit.load,
            count: items.length,
            header: [
              if (widget.superAdmin)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppSegmentedControl<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('Корзина')),
                      ButtonSegment(value: true, label: Text('Архив')),
                    ],
                    selected: {_archived},
                    onSelectionChanged: (value) {
                      setState(() => _archived = value.first);
                      _cubit.load();
                    },
                  ),
                ),
              AppHint(
                _archived
                    ? 'Всё, что убрали из корзины. Любой файл можно вернуть '
                          'на место.'
                    : 'Удалённые папки и документы дел. Файлы Диска — в меню '
                          'Диска, «Удалённые файлы».',
              ),
              const SizedBox(height: 6),
            ],
            empty: AppEmptyState(
              icon: Icons.delete_outline_rounded,
              title: _archived ? 'Архив пуст' : 'Корзина пуста',
            ),
            builder: (context, index) => _row(items[index]),
          );
        },
      );

  Widget _row(TrashItem item) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      FileRow(
        key: ValueKey('trash-${item.id}'),
        leading: FileBadge(kind: item.folder ? null : item.kind),
        title: item.name,
        subtitleLines: 5,
        subtitle: [
          item.folder
              ? 'Папка · документов: ${item.documents}'
              : fileSizeLabel(item.size),
          joinFacts([item.clientName, item.matterName]),
          'Удалено: ${actorLabel(item.deleted)}',
        ].where((line) => line.isNotEmpty).join('\n'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            RowButton(
              icon: Icons.restore_rounded,
              tooltip: 'Восстановить: ${item.name}',
              onPressed: () => _restore(item),
            ),
            if (item.canPurge && !_archived)
              RowButton(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Убрать из корзины: ${item.name}',
                onPressed: () => _purge(item),
              ),
          ],
        ),
      ),
    ],
  );
}

const _requestColors = {
  RequestStatus.pending: filesAmber,
  RequestStatus.approved: filesGreen,
  RequestStatus.rejected: filesRed,
};

class RequestsTab extends StatefulWidget {
  const RequestsTab({
    super.key,
    required this.env,
    required this.cubit,
    required this.manager,
    required this.all,
    required this.onAll,
  });

  final FilesEnv env;
  final RequestsCubit cubit;
  final bool manager;
  final bool all;
  final ValueChanged<bool> onAll;

  @override
  State<RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends State<RequestsTab> {
  String? _busy;

  Future<void> _decide(AccessRequest request, {required bool approve}) async {
    if (_busy != null) return;
    final FileLevel? level;
    if (approve) {
      level = await pickFileLevel(
        context,
        title: 'Какой доступ выдать?',
        levels: const [FileLevel.read, FileLevel.edit, FileLevel.manage],
        selected: request.level,
      );
      if (level == null || !mounted) return;
    } else {
      level = null;
      final sure = await showAppConfirmSheet(
        context: context,
        title: 'Отклонить запрос?',
        message: '${request.user.name} · ${request.matterName}',
        confirmLabel: 'Отклонить',
        danger: true,
      );
      if (!sure || !mounted) return;
    }
    setState(() => _busy = request.id);
    await filesAct(
      context,
      widget.cubit.run(
        () => widget.env.matters.decide(request.id, level: level),
      ),
      approve ? 'Доступ выдан' : 'Запрос отклонён',
    );
    if (mounted) setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<RequestsCubit, RequestsState>(
        bloc: widget.cubit,
        builder: (context, state) {
          final requests = state.data ?? const <AccessRequest>[];
          return FilesList(
            loading: state.loading,
            error: state.error,
            onRefresh: widget.cubit.load,
            count: requests.length,
            padding: PageInsets.list(context),
            header: [
              if (widget.manager)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppSegmentedControl<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('Ожидают')),
                      ButtonSegment(value: true, label: Text('Все')),
                    ],
                    selected: {widget.all},
                    onSelectionChanged: (value) => widget.onAll(value.first),
                  ),
                )
              else
                const AppHint(
                  'Запросить доступ к делу можно на вкладке «Дела».',
                ),
            ],
            empty: const AppEmptyState(
              icon: Icons.lock_open_rounded,
              title: 'Запросов нет',
            ),
            builder: (context, index) => _row(requests[index]),
          );
        },
      );

  Widget _row(AccessRequest request) {
    final pending = request.status == RequestStatus.pending;
    return Column(
      key: ValueKey('request-${request.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FileRow(
          leading: const AppSheetIconTile(icon: Icons.lock_open_rounded),
          title: request.matterName,
          subtitleLines: 12,
          subtitle: [
            joinFacts([
              request.clientName,
              if (widget.manager) request.user.name,
            ]),
            joinFacts([request.level.label, fileDate(request.createdAt)]),
            request.reason,
            if (!pending) 'Решение: ${actorLabel(request.decided)}',
          ].where((line) => line.isNotEmpty).join('\n'),
          tags: [
            AppTag(
              label: request.status.label,
              color: _requestColors[request.status]!,
            ),
          ],
        ),
        if (widget.manager && pending)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy == null
                        ? () => _decide(request, approve: false)
                        : null,
                    child: const Text('Отклонить'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy == null
                        ? () => _decide(request, approve: true)
                        : null,
                    child: Text(
                      _busy == request.id ? 'Сохраняем…' : 'Одобрить',
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
