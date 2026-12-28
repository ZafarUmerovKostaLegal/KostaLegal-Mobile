import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../../domain/file_repository.dart';
import '../bloc/doc_search_cubit.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'access_request_sheet.dart';

typedef DirectoryCubit = FilesLoadCubit<FilesDirectory>;
typedef DirectoryState = FilesLoadState<FilesDirectory>;

enum MattersScope { mine, all, documents }

class MattersTab extends StatefulWidget {
  const MattersTab({
    super.key,
    required this.env,
    required this.onMatter,
    required this.onDocument,
    required this.onPreview,
    required this.onRequested,
    required this.onMore,
  });

  final FilesEnv env;
  final ValueChanged<String> onMatter;
  final ValueChanged<MatterDoc> onDocument;
  final ValueChanged<MatterDoc> onPreview;
  final VoidCallback onRequested;
  final VoidCallback onMore;

  @override
  State<MattersTab> createState() => _MattersTabState();
}

class _MattersTabState extends State<MattersTab> {
  final _search = TextEditingController();
  late final _documents = DocSearchCubit(repository: widget.env.matters);
  MattersScope _scope = MattersScope.mine;
  bool _favorites = false;

  @override
  void dispose() {
    _search.dispose();
    _documents.close();
    super.dispose();
  }

  void _select(MattersScope scope) {
    setState(() => _scope = scope);
    if (scope == MattersScope.documents) _documents.search(_search.text);
  }

  Future<void> _request(FilesDirectory directory) async {
    final sent = await showAppSheet<bool>(
      context: context,
      builder: (_) => AccessRequestSheet(
        repository: widget.env.matters,
        matters: directory.requestable,
      ),
    );
    if (sent != true || !mounted) return;
    context.showAppMessage('Запрос отправлен партнёрам');
    widget.onRequested();
  }

  Future<void> _star(FilesClient client) => filesAct(
    context,
    context.read<DirectoryCubit>().run(
      () => widget.env.matters.favorite(
        FavoriteKind.client,
        client.id,
        matterId: '',
        on: !client.favorite,
      ),
    ),
  );

  Future<void> _kind() async {
    final picked = await showAppActionSheet<(FileKind?,)>(
      context: context,
      title: 'Тип документа',
      icon: Icons.tune_rounded,
      caption: '',
      actions: [
        AppSheetActionItem(
          value: (null,),
          icon: Icons.apps_rounded,
          label: 'Все типы',
          selected: _documents.state.kind == null,
        ),
        for (final kind in FileKind.values)
          AppSheetActionItem(
            value: (kind,),
            icon: fileKindIcon(kind),
            label: kind.label,
            selected: _documents.state.kind == kind,
          ),
      ],
    );
    if (picked != null && mounted) _documents.filter(picked.$1);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<DirectoryCubit, DirectoryState>(
    builder: (context, state) {
      final directory = state.data ?? const FilesDirectory();
      final documents = _scope == MattersScope.documents;
      return Column(
        children: [
          PageGutter(
            child: Row(
              children: [
                Expanded(
                  child: AppSearchField(
                    controller: _search,
                    hint: documents
                        ? 'Название, описание или номер'
                        : 'Дело, код или клиент',
                    onChanged: (query) {
                      if (documents) {
                        _documents.search(query);
                      } else {
                        setState(() {});
                      }
                    },
                  ),
                ),
                if (documents) ...[
                  const SizedBox(width: 8),
                  BlocBuilder<DocSearchCubit, DocSearchState>(
                    bloc: _documents,
                    builder: (context, state) => AppToolButton(
                      icon: Icons.tune_rounded,
                      tooltip: 'Тип документа',
                      badge: state.kind == null ? 0 : 1,
                      onPressed: _kind,
                    ),
                  ),
                ] else ...[
                  const SizedBox(width: 8),
                  AppToolButton(
                    icon: _favorites
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    tooltip: 'Только избранные',
                    filled: _favorites,
                    onPressed: () => setState(() => _favorites = !_favorites),
                  ),
                ],
                if (!documents && directory.requestable.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  AppToolButton(
                    icon: Icons.lock_open_rounded,
                    tooltip: 'Запросить доступ',
                    onPressed: () => _request(directory),
                  ),
                ],
                const SizedBox(width: 8),
                AppToolButton(
                  icon: Icons.more_horiz_rounded,
                  tooltip: 'Ещё',
                  onPressed: widget.onMore,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          PageGutter(
            child: SizedBox(
              width: double.infinity,
              child: AppSegmentedControl<MattersScope>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: MattersScope.mine, label: Text('Мои')),
                  ButtonSegment(value: MattersScope.all, label: Text('Все')),
                  ButtonSegment(
                    value: MattersScope.documents,
                    label: Text('Документы'),
                  ),
                ],
                selected: {_scope},
                onSelectionChanged: (value) => _select(value.first),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: documents ? _found() : _matters(directory, state)),
        ],
      );
    },
  );

  Widget _matters(FilesDirectory directory, DirectoryState state) {
    final mine = _scope == MattersScope.mine;
    final searching = _search.text.trim().isNotEmpty || _favorites;
    final rows = <Object>[
      for (final client in visibleClients(
        directory,
        mine: mine,
        favorites: _favorites,
        query: _search.text,
      )) ...[client, ...client.matters],
    ];
    return FilesList(
      loading: state.loading,
      error: state.error,
      onRefresh: context.read<DirectoryCubit>().load,
      count: rows.length,
      empty: searching
          ? const AppEmptyState(
              icon: Icons.search_off_rounded,
              title: 'Ничего не найдено',
            )
          : AppEmptyState(
              icon: Icons.work_outline_rounded,
              title: mine ? 'У вас пока нет дел' : 'Нет доступных дел',
              text: mine
                  ? 'Вы не назначены ни на одно дело в учёте времени'
                  : 'Доступ выдаётся через учёт времени или по запросу',
              action: mine
                  ? TextButton(
                      onPressed: () => _select(MattersScope.all),
                      child: const Text('Показать все'),
                    )
                  : null,
            ),
      builder: (context, index) => switch (rows[index]) {
        final FilesClient client => Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  client.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (client.archived)
                const AppTag(label: 'Архив', color: filesGray),
              RowButton(
                icon: client.favorite
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
                tooltip: client.favorite
                    ? 'Убрать из избранного: ${client.name}'
                    : 'В избранное: ${client.name}',
                onPressed: () => _star(client),
              ),
            ],
          ),
        ),
        final FilesMatter matter => MatterRow(
          matter: matter,
          showClient: false,
          onTap: () => widget.onMatter(matter.id),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }

  Widget _found() => BlocBuilder<DocSearchCubit, DocSearchState>(
    bloc: _documents,
    builder: (context, state) {
      final documents = state.result?.documents ?? const <MatterDoc>[];
      final total = state.result?.total ?? 0;
      return FilesList(
        loading: state.loading,
        error: state.error,
        onRefresh: _documents.refresh,
        count: documents.length,
        header: [
          if (documents.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: AppHint(
                total > documents.length
                    ? 'Найдено: $total, показаны первые ${documents.length}'
                    : 'Найдено: $total',
              ),
            ),
        ],
        empty: state.idle
            ? const AppEmptyState(
                icon: Icons.manage_search_rounded,
                title: 'Поиск документов',
                text:
                    'Введите название, описание или номер KL-000123. Поиск '
                    'идёт по делам, к которым у вас есть доступ.',
              )
            : const AppEmptyState(
                icon: Icons.search_off_rounded,
                title: 'Документы не найдены',
              ),
        builder: (context, index) => DocRow(
          doc: documents[index],
          showMatter: true,
          onOpen: () => widget.onDocument(documents[index]),
          onPreview: () => widget.onPreview(documents[index]),
        ),
      );
    },
  );
}

class MatterRow extends StatelessWidget {
  const MatterRow({
    super.key,
    required this.matter,
    required this.onTap,
    this.showClient = true,
  });

  final FilesMatter matter;
  final VoidCallback onTap;
  final bool showClient;

  @override
  Widget build(BuildContext context) => FileRow(
    key: ValueKey('matter-${matter.id}'),
    leading: const FileBadge(),
    title: matter.name,
    subtitle: [
      if (showClient) matter.clientName,
      joinFacts([
        matter.code,
        matter.documents == 0 && !showClient ? 'Нет документов' : '',
        if (matter.documents > 0) 'Документов: ${matter.documents}',
        if (matter.level == FileLevel.read) 'только просмотр',
      ]),
    ].where((line) => line.isNotEmpty).join('\n'),
    tags: [if (matter.closed) const AppTag(label: 'Закрыто', color: filesGray)],
    faded: matter.closed,
    onTap: onTap,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (matter.favorite)
          const AppIcon(Icons.star_rounded, size: 18, color: filesFolder),
        AppIcon(
          Icons.chevron_right_rounded,
          size: 20,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ],
    ),
  );
}
