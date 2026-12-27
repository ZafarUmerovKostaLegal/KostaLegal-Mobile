import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/domain/admin_logic.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../../file_manager/presentation/files_ui.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/tt_projects_logic.dart';
import '../../time_tracking_composition.dart';
import '../bloc/tt_catalog_cubit.dart';
import '../projects_env.dart';
import '../tt_projects_ui.dart';

class TtProjectsPanel extends StatelessWidget {
  const TtProjectsPanel({super.key, required this.canManage, this.env});

  final bool canManage;
  final ProjectsEnv? env;

  @override
  Widget build(BuildContext context) {
    final env = this.env ?? TimeTrackingRouteDependencies.of(context).projects!;
    return BlocProvider(
      create: (_) => TtCatalogCubit(env, withBudgets: true)..load(),
      child: _ProjectsView(canManage: canManage, env: env),
    );
  }
}

class _ProjectsView extends StatefulWidget {
  const _ProjectsView({required this.canManage, required this.env});

  final bool canManage;
  final ProjectsEnv env;

  @override
  State<_ProjectsView> createState() => _ProjectsViewState();
}

class _ProjectsViewState extends State<_ProjectsView> {
  final _search = TextEditingController();
  ProjectFilter _filter = const ProjectFilter();

  TtCatalogCubit get _cubit => context.read();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openFilter(TtCatalogState state) async {
    final filter = await showAppSheet<ProjectFilter>(
      context: context,
      builder: (_) => _FilterSheet(filter: _filter, state: state),
    );
    if (filter != null && mounted) setState(() => _filter = filter);
  }

  void _show(ProjectState? state) {
    setState(() => _filter = _filter.withState(state));
    _cubit.show(state);
  }

  Future<void> _go(Future<void> Function() open) async {
    await open();
    if (mounted) await _cubit.load();
  }

  @override
  Widget build(BuildContext context) => ResponsivePageBody(
    edgeToEdge: true,
    child: BlocBuilder<TtCatalogCubit, TtCatalogState>(
      builder: (context, state) {
        final now = widget.env.now();
        final rows = [
          for (final group in groupProjects(
            state.projects,
            state.clientNames,
            _filter,
            partners: {for (final partner in state.partners) partner.id},
            now: now,
          )) ...[group, ...group.projects],
        ];
        return Column(
          children: [
            const SizedBox(height: 10),
            PageGutter(
              child: Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: _search,
                      hint: 'Проект, код или клиент',
                      onChanged: (query) =>
                          setState(() => _filter = _filter.withQuery(query)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppToolButton(
                    icon: Icons.tune_rounded,
                    tooltip: 'Фильтр',
                    badge: _filter.count,
                    onPressed: () => _openFilter(state),
                  ),
                  if (widget.canManage) ...[
                    const SizedBox(width: 8),
                    AppToolButton(
                      icon: Icons.add_rounded,
                      tooltip: 'Новый проект',
                      filled: true,
                      onPressed: () => _go(() => openNewProject(context)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
            _StateChips(
              selected: _filter.state,
              projects: state.projects,
              now: now,
              onSelected: _show,
            ),
            const SizedBox(height: 6),
            Expanded(
              child: FilesList(
                loading: state.loading,
                error: state.error,
                onRefresh: _cubit.load,
                count: rows.length,
                empty: AppEmptyState(
                  icon: Icons.folder_outlined,
                  title: _filter.query.trim().isEmpty && _filter.count == 0
                      ? 'Здесь пока пусто'
                      : 'Ничего не нашли',
                ),
                builder: (context, index) => switch (rows[index]) {
                  final ProjectGroup group => Padding(
                    padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
                    child: Text(
                      '${group.client} · ${group.projects.length}',
                      style: adminNoteStyle(
                        context,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  final ProjectInfo project => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ProjectCard(
                      key: ValueKey(project.id),
                      project: project,
                      state: projectState(project, now),
                      use: state.budgets[project.id],
                      onTap: () => _go(() => openProject(context, project)),
                    ),
                  ),
                  _ => const SizedBox.shrink(),
                },
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _StateChips extends StatelessWidget {
  const _StateChips({
    required this.selected,
    required this.projects,
    required this.now,
    required this.onSelected,
  });

  final ProjectState? selected;
  final List<ProjectInfo> projects;
  final DateTime now;
  final ValueChanged<ProjectState?> onSelected;

  @override
  Widget build(BuildContext context) {
    final counts = <ProjectState, int>{};
    for (final project in projects) {
      final state = projectState(project, now);
      counts[state] = (counts[state] ?? 0) + 1;
    }
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: PageInsets.horizontal(context),
        children: [
          for (final state in [...ProjectState.values, null])
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(
                  state == null
                      ? 'Все · ${projects.length}'
                      : '${state.group} · ${counts[state] ?? 0}',
                ),
                selected: state == selected,
                showCheckmark: false,
                onSelected: (_) => onSelected(state),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    super.key,
    required this.project,
    required this.state,
    required this.use,
    required this.onTap,
  });

  final ProjectInfo project;
  final ProjectState state;
  final ProjectBudgetUse? use;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final use = this.use;
    final limit = use?.limit;
    final currency =
        formOfProject(project).budget == ProjectBudgetKind.hours &&
            project.type != ProjectType.hourPackage
        ? null
        : project.currency;
    return AdminCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            project.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: adminTitleStyle(context),
          ),
          const SizedBox(height: 2),
          Text(
            [
              if (project.code.isNotEmpty) project.code,
              projectTypeLabel(project),
              if (projectDates(project).isNotEmpty) projectDates(project),
            ].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: adminNoteStyle(context),
          ),
          if (state != ProjectState.active) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: ProjectStateTag(state),
            ),
          ],
          if (use != null && use.configured && limit != null && limit > 0) ...[
            const SizedBox(height: 8),
            UsageBar(use.percent ?? (use.spent ?? 0) / limit * 100),
            const SizedBox(height: 5),
            Text(
              'Израсходовано ${amountOrHours(use.spent ?? 0, currency)} '
              'из ${amountOrHours(limit, currency)}',
              style: adminNoteStyle(context),
            ),
          ] else if (use != null) ...[
            const SizedBox(height: 4),
            Text(
              'Учтено ${formatHours(use.hours)} ч',
              style: adminNoteStyle(context),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.filter, required this.state});

  final ProjectFilter filter;
  final TtCatalogState state;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String? _client = widget.filter.clientId;
  late int? _partner = widget.filter.partnerId;

  static const _none = AdminPartner(id: noPartner, name: 'Без партнёра');

  String? get _partnerName {
    for (final partner in [_none, ...widget.state.partners]) {
      if (partner.id == _partner) return partner.name;
    }
    return null;
  }

  Future<void> _pickClient() async {
    final used = {for (final p in widget.state.projects) p.clientId};
    final client = await pickClient(context, [
      for (final client in widget.state.clients)
        if (used.contains(client.id)) client,
    ], selected: _client);
    if (client != null && mounted) setState(() => _client = client.id);
  }

  Future<void> _pickPartner() async {
    final partner = await showAppSearchSheet<AdminPartner>(
      context: context,
      title: 'Партнёр',
      icon: Icons.handshake_outlined,
      searchHint: 'Имя партнёра',
      emptyText: 'Партнёры не найдены',
      search: (query) => [
        for (final partner in [_none, ...widget.state.partners])
          if (partner.name.toLowerCase().contains(query.trim().toLowerCase()))
            partner,
      ],
      itemBuilder: (_, partner, onTap) => AppSheetAction(
        icon: Icons.person_outline_rounded,
        label: partner.name,
        selected: partner.id == _partner,
        trailing: partner.id == _partner ? null : const SizedBox.shrink(),
        onTap: onTap,
      ),
    );
    if (partner != null && mounted) setState(() => _partner = partner.id);
  }

  void _apply({required bool reset}) => Navigator.pop(
    context,
    ProjectFilter(
      query: widget.filter.query,
      state: widget.filter.state,
      clientId: reset ? null : _client,
      partnerId: reset ? null : _partner,
    ),
  );

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
    header: const AppSheetHeader(
      icon: Icons.tune_rounded,
      title: 'Фильтр проектов',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppLabeledField(
          label: 'Клиент',
          child: AppPickerField(
            value: widget.state.clientNames[_client],
            placeholder: 'Все клиенты',
            leading: Icons.business_outlined,
            onTap: _pickClient,
            onClear: () => setState(() => _client = null),
          ),
        ),
        AppLabeledField(
          label: 'Партнёр',
          child: AppPickerField(
            value: _partnerName,
            placeholder: 'Все партнёры',
            leading: Icons.handshake_outlined,
            onTap: _pickPartner,
            onClear: () => setState(() => _partner = null),
          ),
        ),
      ],
    ),
    footer: AppSheetFooterButtons(
      secondaryLabel: 'Сбросить',
      onSecondary: () => _apply(reset: true),
      primaryLabel: 'Показать',
      onPrimary: () => _apply(reset: false),
    ),
  );
}
