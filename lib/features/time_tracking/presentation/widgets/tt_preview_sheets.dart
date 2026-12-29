import 'package:flutter/material.dart';

import '../../../../core/text/keyboard_layout.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_catalog.dart';
import '../../domain/entities/tt_report_entry.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/tt_report_logic.dart';
import '../../domain/tt_report_period.dart';
import '../bloc/tt_report_preview_cubit.dart';
import '../tt_report_ui.dart';
import 'tt_report_user_picker_sheet.dart';

enum TtEntryAction { edit, duplicate, reassign, color, delete }

Future<TtEntryAction?> pickTtEntryAction(
  BuildContext context, {
  required TtReportEntry entry,
  required String? lock,
  required bool canReassign,
}) {
  final open = lock == null;
  return showAppActionSheet<TtEntryAction>(
    context: context,
    icon: Icons.schedule_rounded,
    caption:
        '${entry.employeeName} · '
        '${ttFormatShortIso(entry.workDate, withYear: true)} · '
        '${ttFormatHours(entry.hours)}',
    title: entry.taskName.isEmpty ? 'Запись времени' : entry.taskName,
    actions: [
      AppSheetActionItem(
        value: TtEntryAction.edit,
        icon: Icons.edit_outlined,
        label: 'Изменить',
        hint: lock,
        enabled: open,
      ),
      AppSheetActionItem(
        value: TtEntryAction.duplicate,
        icon: Icons.copy_rounded,
        label: 'Дублировать',
        enabled: open,
      ),
      if (canReassign)
        AppSheetActionItem(
          value: TtEntryAction.reassign,
          icon: Icons.swap_horiz_rounded,
          label: 'Передать сотруднику',
          enabled: open,
        ),
      AppSheetActionItem(
        value: TtEntryAction.color,
        icon: Icons.palette_outlined,
        label: 'Цвет',
        enabled: open,
      ),
      AppSheetActionItem(
        value: TtEntryAction.delete,
        icon: Icons.delete_outline_rounded,
        label: 'Удалить',
        enabled: open,
        danger: true,
        separated: true,
      ),
    ],
  );
}

enum TtPreviewAction { view, xlsx, csv }

Future<TtPreviewAction?> pickTtPreviewAction(
  BuildContext context, {
  required bool showsEntries,
  required bool detailed,
}) => showAppActionSheet<TtPreviewAction>(
  context: context,
  icon: Icons.more_horiz_rounded,
  caption: 'Превью отчёта',
  title: 'Действия',
  actions: [
    if (showsEntries)
      AppSheetActionItem(
        value: TtPreviewAction.view,
        icon: detailed
            ? Icons.view_headline_rounded
            : Icons.view_agenda_outlined,
        label: detailed ? 'Краткий вид' : 'Подробный вид',
        hint: detailed
            ? 'Меньше текста в карточках'
            : 'Ставка, клиент и полное описание',
      ),
    const AppSheetActionItem(
      value: TtPreviewAction.xlsx,
      icon: Icons.table_chart_outlined,
      label: 'Скачать Excel',
      hint: 'Итоги по строкам отчёта',
    ),
    const AppSheetActionItem(
      value: TtPreviewAction.csv,
      icon: Icons.description_outlined,
      label: 'Скачать CSV',
      hint: 'Все записи построчно',
    ),
  ],
);

Future<TtExportFormat?> pickTtExportFormat(BuildContext context) =>
    showAppActionSheet<TtExportFormat>(
      context: context,
      icon: Icons.download_rounded,
      caption: 'Отчёты',
      title: 'Скачать отчёт',
      actions: const [
        AppSheetActionItem(
          value: TtExportFormat.xlsx,
          icon: Icons.table_chart_outlined,
          label: 'Excel',
          hint: 'Итоги по строкам отчёта',
        ),
        AppSheetActionItem(
          value: TtExportFormat.csv,
          icon: Icons.description_outlined,
          label: 'CSV',
          hint: 'Все записи построчно',
        ),
      ],
    );

typedef TtScopeChoice = ({String color, bool rename});

Future<TtScopeChoice?> pickTtScopeColor(
  BuildContext context, {
  required String selected,
  required Map<String, String> names,
  required bool canName,
}) => showAppSheet<TtScopeChoice>(
  context: context,
  builder: (_) =>
      _ScopeSheet(selected: selected, names: names, canName: canName),
);

class _ScopeSheet extends StatelessWidget {
  const _ScopeSheet({
    required this.selected,
    required this.names,
    required this.canName,
  });

  final String selected;
  final Map<String, String> names;
  final bool canName;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.palette_outlined,
        caption: 'Запись времени',
        title: 'Цвет записи',
        trailing: selected.isEmpty
            ? null
            : TextButton(
                onPressed: () =>
                    Navigator.of(context).pop((color: '', rename: false)),
                child: const Text('Снять'),
              ),
        onClose: () => Navigator.of(context).pop(),
      ),
      body: Column(
        children: [
          for (final color in ttScopePalette)
            AppSheetAction(
              icon: Icons.circle,
              leading: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: ttScopeColor(color),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.outlineVariant),
                ),
              ),
              label: (names[color] ?? '').isEmpty
                  ? 'Без названия'
                  : names[color]!,
              selected: color == selected,
              trailing: canName
                  ? IconButton(
                      onPressed: () => Navigator.of(
                        context,
                      ).pop((color: color, rename: true)),
                      tooltip: 'Переименовать',
                      icon: const AppIcon(Icons.edit_outlined, size: 18),
                    )
                  : null,
              onTap: () =>
                  Navigator.of(context).pop((color: color, rename: false)),
            ),
        ],
      ),
    );
  }
}

typedef TtPreviewScope = ({
  List<int> userIds,
  String teamId,
  TtPreviewProject? project,
});

Future<TtPreviewScope?> showTtPreviewFilters(
  BuildContext context, {
  required List<TtReportFilterUser> users,
  required List<TtTeam> teams,
  required List<int> userIds,
  required String teamId,
  required TtPreviewProject? project,
  Future<List<TtPreviewProject>> Function()? loadProjects,
}) => showAppSheet<TtPreviewScope>(
  context: context,
  builder: (_) => _ScopeFilterSheet(
    project: project,
    loadProjects: loadProjects,
    users: users,
    teams: teams,
    userIds: userIds,
    teamId: teamId,
  ),
);

class _ScopeFilterSheet extends StatefulWidget {
  const _ScopeFilterSheet({
    required this.project,
    required this.loadProjects,
    required this.users,
    required this.teams,
    required this.userIds,
    required this.teamId,
  });

  final TtPreviewProject? project;
  final Future<List<TtPreviewProject>> Function()? loadProjects;
  final List<TtReportFilterUser> users;
  final List<TtTeam> teams;
  final List<int> userIds;
  final String teamId;

  @override
  State<_ScopeFilterSheet> createState() => _ScopeFilterSheetState();
}

class _ScopeFilterSheetState extends State<_ScopeFilterSheet> {
  late TtPreviewProject? _project = widget.project;
  late List<int> _userIds = widget.userIds;
  late String _teamId = widget.teamId;

  Future<void> _pickProject(
    Future<List<TtPreviewProject>> Function() load,
  ) async {
    final next = await pickTtPreviewProject(context, load);
    if (next != null && mounted) setState(() => _project = next);
  }

  void _reset() => setState(() {
    _userIds = const [];
    _teamId = '';
    if (widget.loadProjects != null) _project = null;
  });

  Future<void> _pickUsers() async {
    final next = await pickTtReportUsers(
      context,
      users: widget.users,
      selected: _userIds,
    );
    if (next != null && mounted) setState(() => _userIds = next);
  }

  Future<void> _pickTeam() async {
    final next = await showAppActionSheet<String>(
      context: context,
      icon: Icons.groups_outlined,
      caption: 'Фильтры',
      title: 'Команда',
      actions: [
        for (final team in widget.teams)
          AppSheetActionItem(
            value: team.id,
            icon: Icons.groups_outlined,
            label: team.name,
            hint: team.partnerDisplayName,
            selected: team.id == _teamId,
          ),
      ],
    );
    if (next != null && mounted) setState(() => _teamId = next);
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.tune_rounded,
      caption: 'Превью отчёта',
      title: 'Фильтры',
      trailing: TextButton(onPressed: _reset, child: const Text('Сбросить')),
      onClose: () => Navigator.of(context).pop(),
    ),
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.loadProjects case final load?)
          AppLabeledField(
            label: 'Проект',
            child: AppPickerField(
              value: _project?.name,
              placeholder: 'Все проекты',
              leading: Icons.folder_outlined,
              onTap: () => _pickProject(load),
              onClear: () => setState(() => _project = null),
            ),
          ),
        AppLabeledField(
          label: 'Сотрудники',
          child: AppPickerField(
            value: switch (_userIds) {
              [] => null,
              [final id] => TtPeople({
                for (final u in widget.users) u.id: u,
              }).name(id),
              _ => 'Выбрано: ${_userIds.length}',
            },
            placeholder: 'Все сотрудники',
            leading: Icons.people_outline_rounded,
            onTap: _pickUsers,
            onClear: () => setState(() => _userIds = const []),
          ),
        ),
        if (widget.teams.isNotEmpty)
          AppLabeledField(
            label: 'Команда',
            child: AppPickerField(
              value: widget.teams
                  .where((t) => t.id == _teamId)
                  .firstOrNull
                  ?.name,
              placeholder: 'Все команды',
              leading: Icons.groups_outlined,
              onTap: _pickTeam,
              onClear: () => setState(() => _teamId = ''),
            ),
          ),
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Применить',
      onPrimary: () => Navigator.of(
        context,
      ).pop((userIds: _userIds, teamId: _teamId, project: _project)),
    ),
  );
}

Future<TtPreviewProject?> pickTtPreviewProject(
  BuildContext context,
  Future<List<TtPreviewProject>> Function() load,
) => showAppSheet<TtPreviewProject>(
  context: context,
  expand: true,
  builder: (_) => _ProjectSheet(load: load),
);

class _ProjectSheet extends StatefulWidget {
  const _ProjectSheet({required this.load});

  final Future<List<TtPreviewProject>> Function() load;

  @override
  State<_ProjectSheet> createState() => _ProjectSheetState();
}

class _ProjectSheetState extends State<_ProjectSheet> {
  final _search = TextEditingController();
  late Future<List<TtPreviewProject>> _projects = widget.load();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _retry() {
    final next = widget.load();
    setState(() => _projects = next);
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.folder_outlined,
      title: 'Проект',
      subtitle: 'С записями за период',
      onClose: () => Navigator.of(context).pop(),
    ),
    scrollable: false,
    body: Column(
      children: [
        AppSearchField(
          controller: _search,
          hint: 'Проект или клиент',
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: FutureBuilder(
            future: _projects,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const TtLoadingBlock();
              }
              if (snapshot.error case final error?) {
                return SingleChildScrollView(
                  child: TtReportFailure(
                    text: userErrorText(error),
                    onRetry: _retry,
                  ),
                );
              }
              final variants = searchVariants(_search.text);
              final found = [
                for (final p in snapshot.data ?? const <TtPreviewProject>[])
                  if (matchesSearch('${p.name} ${p.client}', variants)) p,
              ];
              if (found.isEmpty) {
                return const Center(child: AppHint('Проектов не нашли'));
              }
              return ListView.builder(
                itemCount: found.length,
                itemBuilder: (_, i) => AppSheetAction(
                  icon: Icons.folder_outlined,
                  label: found[i].name,
                  hint: found[i].client.isEmpty ? null : found[i].client,
                  onTap: () => Navigator.of(context).pop(found[i]),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}
