import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../domain/file_access_logic.dart';
import '../../domain/file_admin_models.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';
import '../bloc/files_load_cubit.dart';
import '../files_ui.dart';
import 'admin_parts.dart';
import 'matrix_grid.dart';
import 'matter_security_page.dart';
import 'rule_sheet.dart';

class MatrixPage extends StatefulWidget {
  const MatrixPage({super.key, required this.env, required this.directory});

  final FilesEnv env;
  final FilesDirectory directory;

  @override
  State<MatrixPage> createState() => _MatrixPageState();
}

class _MatrixPageState extends State<MatrixPage> {
  bool _files = false;

  @override
  Widget build(BuildContext context) => FilesScaffold(
    title: 'Матрица доступа',
    child: Builder(
      builder: (context) => Column(
        children: [
          const SizedBox(height: 10),
          PageGutter(
            child: SizedBox(
              width: double.infinity,
              child: AppSegmentedControl<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Дела клиента')),
                  ButtonSegment(value: true, label: Text('Папки и файлы')),
                ],
                selected: {_files},
                onSelectionChanged: (value) =>
                    setState(() => _files = value.first),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _files
                ? _MatterMatrixView(
                    env: widget.env,
                    directory: widget.directory,
                  )
                : _ClientMatrixView(
                    env: widget.env,
                    directory: widget.directory,
                  ),
          ),
        ],
      ),
    ),
  );
}

class _HeadText extends StatelessWidget {
  const _HeadText(this.title, this.note);

  final String title;
  final String note;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      if (note.isNotEmpty)
        Text(
          note,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
    ],
  );
}

class _Legend extends StatelessWidget {
  const _Legend(this.items, this.hint);

  final List<(IconData, Color, String)> items;
  final String hint;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: PageInsets.horizontal(context),
    child: Row(
      children: [
        for (final (icon, color, label) in items) ...[
          AppIcon(icon, size: 15, color: context.readableInk(color)),
          const SizedBox(width: 4),
          AppHint(label),
          const SizedBox(width: 12),
        ],
        AppHint(hint),
      ],
    ),
  );
}

class _MatrixBody extends StatelessWidget {
  const _MatrixBody({
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.ready,
    required this.empty,
    required this.child,
  });

  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final bool ready;
  final String? empty;
  final Widget Function() child;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (error case final error?)
        PageGutter(child: AppErrorBanner(error, onRetry: onRetry)),
      SizedBox(
        height: 2,
        child: loading && ready
            ? const LinearProgressIndicator(minHeight: 2)
            : null,
      ),
      Expanded(
        child: !ready
            ? Center(child: loading ? const AppSpinner() : null)
            : empty != null
            ? Center(
                child: AppEmptyState(
                  icon: Icons.search_off_rounded,
                  title: empty!,
                ),
              )
            : child(),
      ),
    ],
  );
}

class _ClientMatrixView extends StatefulWidget {
  const _ClientMatrixView({required this.env, required this.directory});

  final FilesEnv env;
  final FilesDirectory directory;

  @override
  State<_ClientMatrixView> createState() => _ClientMatrixViewState();
}

class _ClientMatrixViewState extends State<_ClientMatrixView> {
  late final _clients = [
    for (final client in widget.directory.clients)
      if (client.matters.isNotEmpty) client,
  ]..sort((a, b) => compareFileNames(a.name, b.name));
  late FilesClient? _client =
      _clients.where((client) => !client.archived).firstOrNull ??
      _clients.firstOrNull;
  late final _cubit = FilesLoadCubit<ClientMatrix>(
    () => widget.env.access.clientMatrix(_client!.id),
  );
  final _search = TextEditingController();
  bool _hideClosed = true;
  bool _onlyExplicit = false;

  @override
  void initState() {
    super.initState();
    if (_client != null) _cubit.load();
  }

  @override
  void dispose() {
    _cubit.close();
    _search.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final client = await showAppSearchSheet<FilesClient>(
      context: context,
      title: 'Клиент',
      icon: Icons.business_center_outlined,
      searchHint: 'Найти клиента',
      emptyText: 'Клиентов не нашли',
      search: (query) => [
        for (final client in _clients)
          if (query.trim().isEmpty || fileMatches(client.name, query.trim()))
            client,
      ],
      itemBuilder: (context, client, onTap) => ListTile(
        key: ValueKey('matrix-client-${client.id}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        title: Text(client.name),
        subtitle: AppHint('Дел: ${client.matters.length}'),
        onTap: onTap,
      ),
    );
    if (client == null || !mounted) return;
    setState(() => _client = client);
    await _cubit.load();
  }

  Future<void> _change(
    StaffPerson person,
    FilesMatter matter,
    FileLevel? level, {
    bool explicit = false,
  }) async {
    final choice = await showRuleSheet<FileLevel>(
      context,
      title: person.name,
      subtitle: matter.name,
      options: matterOptions(),
      selected: level == FileLevel.none ? null : level,
      resetLabel: explicit ? 'Вернуть как в учёте времени' : null,
      notice:
          'Для загрузки файлов и писем из Outlook нужен уровень «Изменение» '
          'или выше.',
    );
    if (choice == null || !mounted) return;
    final next = choice.level;
    if (next != null && next == level && choice.terms.isEmpty) return;
    final scope = (target: AccessTarget.matter, id: matter.id);
    await filesAct(
      context,
      _cubit.run(
        () => next == null
            ? widget.env.access.dropRule(scope, person.id)
            : widget.env.access.putRule(
                scope,
                RuleInput(
                  userId: person.id,
                  userName: person.name,
                  level: next.name,
                  terms: choice.terms,
                ),
              ),
      ),
      'Права обновлены',
    );
  }

  Future<void> _grant(ClientMatrix matrix) async {
    final person = await pickStaff(
      context,
      widget.env.access,
      title: 'Выдать доступ',
    );
    if (person == null || !mounted) return;
    final matter = await pickMatter(context, [
      for (final matter in matrix.matters)
        if (!matter.closed) matter,
    ]);
    if (matter == null || !mounted) return;
    final key = matrixKey(person.id, matter.id);
    await _change(
      person,
      matter,
      matrix.cells[key],
      explicit: matrix.explicit.contains(key),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<FilesLoadCubit<ClientMatrix>, FilesLoadState<ClientMatrix>>(
    bloc: _cubit,
    builder: (context, state) {
      final matrix = state.data ?? const ClientMatrix();
      final matters = [
        for (final matter in matrix.matters)
          if (!_hideClosed || !matter.closed) matter,
      ];
      final query = _search.text.trim();
      final people = [
        for (final person in matrix.people)
          if ((query.isEmpty ||
                  fileMatches('${person.name} ${person.position}', query)) &&
              (!_onlyExplicit ||
                  matters.any(
                    (matter) => matrix.explicit.contains(
                      matrixKey(person.id, matter.id),
                    ),
                  )))
            person,
      ];
      return Column(
        children: [
          PageGutter(
            child: Row(
              children: [
                Expanded(
                  child: AppPickerField(
                    value: _client?.name,
                    placeholder: 'Выберите клиента',
                    onTap: _pick,
                  ),
                ),
                const SizedBox(width: 8),
                AppToolButton(
                  icon: Icons.person_add_alt_1_outlined,
                  tooltip: 'Выдать доступ',
                  filled: true,
                  onPressed: () {
                    if (state.data != null) _grant(matrix);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          PageGutter(
            child: AppSearchField(
              controller: _search,
              hint: 'Найти сотрудника…',
              onChanged: (_) => setState(() {}),
            ),
          ),
          _Toggles([
            (
              'Скрыть закрытые',
              _hideClosed,
              () => setState(() => _hideClosed = !_hideClosed),
            ),
            (
              'Только явные правила',
              _onlyExplicit,
              () => setState(() => _onlyExplicit = !_onlyExplicit),
            ),
          ]),
          _Legend([
            for (final level in [...matterRuleLevels, FileLevel.none])
              (
                matterLevelIcon(level),
                matterLevelColor(level),
                matterLevelLabel(level),
              ),
          ], 'С обводкой — явное правило'),
          const SizedBox(height: 6),
          Expanded(
            child: _MatrixBody(
              loading: state.loading && _client != null,
              error: state.error,
              onRetry: _cubit.load,
              ready: state.data != null,
              empty: matrix.people.isEmpty
                  ? 'У клиента нет назначенных сотрудников'
                  : people.isEmpty || matters.isEmpty
                  ? 'Нет строк по текущим фильтрам'
                  : null,
              child: () => MatrixGrid(
                onRefresh: _cubit.load,
                corner: _HeadText(
                  'Сотрудники: ${people.length}',
                  'Дел: ${matters.length}',
                ),
                columns: [
                  for (final matter in matters)
                    joinFacts([matter.code, matter.name]),
                ],
                rows: people.length,
                head: (row) => _HeadText(
                  people[row].name,
                  'доступ: ${matters.where((matter) {
                    final level = matrix.cells[matrixKey(people[row].id, matter.id)] ?? FileLevel.none;
                    return level != FileLevel.none && level != FileLevel.deny;
                  }).length} из ${matters.length}',
                ),
                cell: (row, column) {
                  final person = people[row];
                  final matter = matters[column];
                  final key = matrixKey(person.id, matter.id);
                  final level = matrix.cells[key] ?? FileLevel.none;
                  final explicit = matrix.explicit.contains(key);
                  return MatrixCell(
                    icon: matterLevelIcon(level),
                    color: matterLevelColor(level),
                    label:
                        '${person.name}, ${matter.name}: '
                        '${matterLevelLabel(level)}',
                    ruled: explicit,
                    onTap: () =>
                        _change(person, matter, level, explicit: explicit),
                  );
                },
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _Toggles extends StatelessWidget {
  const _Toggles(this.items);

  final List<(String, bool, VoidCallback)> items;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: PageInsets.horizontal(context),
    child: Material(
      color: Colors.transparent,
      child: Row(
        children: [
          for (final (label, on, toggle) in items) ...[
            FilterChip(
              label: Text(label),
              selected: on,
              onSelected: (_) => toggle(),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    ),
  );
}

class _MatterMatrixView extends StatefulWidget {
  const _MatterMatrixView({required this.env, required this.directory});

  final FilesEnv env;
  final FilesDirectory directory;

  @override
  State<_MatterMatrixView> createState() => _MatterMatrixViewState();
}

class _MatterMatrixViewState extends State<_MatterMatrixView> {
  late final _matters = [
    for (final client in widget.directory.clients) ...client.matters,
  ];
  late FilesMatter? _matter =
      _matters.where((matter) => !matter.closed).firstOrNull ??
      _matters.firstOrNull;
  late final _cubit = FilesLoadCubit<MatterMatrix>(
    () => widget.env.access.matterMatrix(_matter!.id),
  );
  final _search = TextEditingController();
  final _people = TextEditingController();
  Set<String> _opened = {};
  bool _onlyRules = false;

  @override
  void initState() {
    super.initState();
    if (_matter != null) _cubit.load();
  }

  @override
  void dispose() {
    _cubit.close();
    _search.dispose();
    _people.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final matter = await pickMatter(context, _matters);
    if (matter == null || !mounted) return;
    setState(() {
      _matter = matter;
      _opened = {};
    });
    await _cubit.load();
  }

  Future<void> _change(
    MatrixPerson person,
    AccessScope scope,
    String name,
    ShareLevel level,
    ShareRule? rule,
  ) async {
    final file = scope.target == AccessTarget.document;
    final choice = await showRuleSheet<ShareLevel>(
      context,
      title: person.name,
      subtitle: name,
      options: shareOptions(
        file ? fileRuleLevels : folderRuleLevels,
        file: file,
      ),
      selected: rule?.level ?? (level == ShareLevel.none ? null : level),
      terms: rule?.terms ?? const RuleTerms(),
      resetLabel: rule == null
          ? null
          : file
          ? 'Убрать правило — как в папке'
          : 'Убрать правило папки',
      notice: rule == null
          ? 'Выберите уровень — правило сохранится только здесь'
          : '',
    );
    if (choice == null || !mounted) return;
    final next = choice.level;
    await filesAct(
      context,
      _cubit.run(
        () => next == null
            ? widget.env.access.dropRule(scope, person.id)
            : widget.env.access.putRule(
                scope,
                RuleInput(
                  userId: person.id,
                  userName: person.name,
                  level: next.name,
                  terms: choice.terms,
                ),
              ),
      ),
      'Доступ обновлён',
    );
  }

  MatrixCell _cell(MatterMatrix matrix, MatrixRow row, MatrixPerson person) {
    final folder = row.folder;
    final file = row.file;
    final id = folder?.id ?? file!.id;
    final name = folder?.name ?? file!.name;
    final key = matrixKey(person.id, id);
    final level = folder != null
        ? folderCell(matrix, person, id)
        : fileCell(matrix, person, file!);
    final rule = folder != null
        ? matrix.folderRules[key]
        : matrix.fileRules[key];
    final fixed =
        person.partner || (file != null && file.createdById == person.id);
    return MatrixCell(
      icon: shareIcon(level),
      color: shareColor(level),
      label: '${person.name}, $name: ${level.label}',
      ruled: rule != null,
      onTap: fixed
          ? null
          : () => _change(
              person,
              (
                target: folder == null
                    ? AccessTarget.document
                    : AccessTarget.folder,
                id: id,
              ),
              name,
              level,
              rule,
            ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<FilesLoadCubit<MatterMatrix>, FilesLoadState<MatterMatrix>>(
        bloc: _cubit,
        builder: (context, state) {
          final matrix = state.data ?? const MatterMatrix();
          final people = matrixPeople(
            matrix,
            query: _people.text,
            onlyRules: _onlyRules,
          );
          final rows = matrixRows(matrix, query: _search.text, opened: _opened);
          final all =
              matrix.folders.isNotEmpty &&
              matrix.folders.every((folder) => _opened.contains(folder.id));
          return Column(
            children: [
              PageGutter(
                child: Row(
                  children: [
                    Expanded(
                      child: AppPickerField(
                        value: _matter?.name,
                        placeholder: 'Выберите дело',
                        onTap: _pick,
                      ),
                    ),
                    if (_matter case final matter?) ...[
                      const SizedBox(width: 8),
                      AppToolButton(
                        icon: Icons.shield_outlined,
                        tooltip: 'Все права дела',
                        onPressed: () async {
                          await openFilesPage(
                            context,
                            MatterSecurityPage(
                              env: widget.env,
                              matterId: matter.id,
                              title: matter.name,
                            ),
                          );
                          await _cubit.load();
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              PageGutter(
                child: Row(
                  children: [
                    Expanded(
                      child: AppSearchField(
                        controller: _search,
                        hint: 'Папка или файл…',
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppSearchField(
                        controller: _people,
                        hint: 'Сотрудник…',
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),
              _Toggles([
                (
                  'Только с особыми правами',
                  _onlyRules,
                  () => setState(() => _onlyRules = !_onlyRules),
                ),
                (
                  all ? 'Свернуть всё' : 'Раскрыть всё',
                  false,
                  () => setState(
                    () => _opened = all
                        ? {}
                        : {for (final folder in matrix.folders) folder.id},
                  ),
                ),
              ]),
              _Legend([
                for (final level in [...folderRuleLevels, ShareLevel.none])
                  (shareIcon(level), shareColor(level), level.label),
              ], 'С обводкой — своё правило'),
              if (matrix.truncated)
                PageGutter(
                  child: AppHint(
                    'Показаны первые ${matrix.documents.length} файлов дела.',
                  ),
                ),
              const SizedBox(height: 6),
              Expanded(
                child: _MatrixBody(
                  loading: state.loading && _matter != null,
                  error: state.error,
                  onRetry: _cubit.load,
                  ready: state.data != null,
                  empty: matrix.people.isEmpty
                      ? 'К делу пока никто не назначен'
                      : people.isEmpty || rows.isEmpty
                      ? 'Нет строк по текущим фильтрам'
                      : null,
                  child: () => MatrixGrid(
                    onRefresh: _cubit.load,
                    corner: _HeadText(
                      'Папок: ${matrix.folders.length} · файлов: '
                          '${matrix.documents.length}',
                      'Сотрудники: ${people.length}',
                    ),
                    columns: [for (final person in people) person.name],
                    rows: rows.length,
                    head: (index) => _head(rows[index]),
                    cell: (row, column) =>
                        _cell(matrix, rows[row], people[column]),
                  ),
                ),
              ),
            ],
          );
        },
      );

  Widget _head(MatrixRow row) {
    final folder = row.folder;
    final opened = folder != null && _opened.contains(folder.id);
    return InkWell(
      onTap: folder == null
          ? null
          : () => setState(
              () => _opened = opened
                  ? _opened.difference({folder.id})
                  : {..._opened, folder.id},
            ),
      child: Row(
        children: [
          SizedBox(width: (row.depth * 10.0).clamp(0, 40)),
          AppIcon(
            folder == null
                ? fileKindIcon(row.file!.kind)
                : opened
                ? Icons.folder_open_rounded
                : Icons.folder_outlined,
            size: 17,
            color: folder == null ? fileKindColor(row.file!.kind) : filesFolder,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _HeadText(
              folder?.name ?? row.file!.name,
              folder != null
                  ? (folder.inherit ? '' : 'без наследования')
                  : row.file!.restricted
                  ? 'конфиденциальный'
                  : '',
            ),
          ),
        ],
      ),
    );
  }
}
