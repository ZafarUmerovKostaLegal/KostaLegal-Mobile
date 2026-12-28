import 'package:flutter/material.dart';

import '../../../../core/auth/org_roles.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/text/keyboard_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/hub_layout.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../bloc/hub_cubit.dart';
import '../hub_ui.dart';
import 'hub_layout_menu.dart';
import 'hub_task_tile.dart';

class HubProjectsTab extends StatefulWidget {
  const HubProjectsTab({
    super.key,
    required this.state,
    required this.cubit,
    required this.onOpen,
  });

  final HubState state;
  final HubCubit cubit;
  final ValueChanged<HubProject> onOpen;

  @override
  State<HubProjectsTab> createState() => _HubProjectsTabState();
}

class _HubProjectsTabState extends State<HubProjectsTab> {
  final _search = TextEditingController();
  bool _archive = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final projects = searchAnyLayout(_search.text, (query) {
      final words = normalizeOrgRoleKey(query).split(' ');
      return [
        for (final project in state.stats.projects)
          if (words.every(normalizeOrgRoleKey(project.name).contains)) project,
      ];
    });
    final searching = _search.text.trim().isNotEmpty;
    final groups = groupHubProjects(
      projects,
      state.layout,
      searching: searching,
    );
    return Column(
      children: [
        PageGutter(
          child: Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: _search,
                  hint: 'Проект или клиент',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.create_new_folder_outlined,
                tooltip: 'Новая папка',
                onPressed: () => createHubFolder(context, widget.cubit),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (state.teamError case final error?)
          PageGutter(child: AppErrorBanner(error, onRetry: widget.cubit.load)),
        Expanded(
          child: RefreshIndicator.adaptive(
            onRefresh: widget.cubit.load,
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: PageInsets.list(context),
              children: [
                if (projects.isEmpty)
                  state.loading
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 48),
                          child: Center(child: AppSpinner()),
                        )
                      : state.teamError != null
                      ? const SizedBox.shrink()
                      : const AppEmptyState(
                          icon: Icons.work_outline_rounded,
                          title: 'Проектов нет',
                        ),
                for (final (:folder, projects: rows) in groups.folders) ...[
                  _folder(folder, rows.length, searching),
                  if (searching || !folder.collapsed)
                    if (rows.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(left: 18, bottom: 10),
                        child: AppHint('В папке пока нет проектов'),
                      )
                    else
                      ...rows.map(_tile),
                ],
                if (groups.folders.isNotEmpty && groups.loose.isNotEmpty)
                  const AppSectionTitle('Без папки'),
                ...groups.loose.map(_tile),
                if (groups.archived.isNotEmpty) ...[
                  HubGroupHeader(
                    key: const ValueKey('hub-projects-archive'),
                    label: 'Архив',
                    count: groups.archived.length,
                    color: hubGray,
                    open: searching || _archive,
                    onTap: () => setState(() => _archive = !_archive),
                  ),
                  if (searching || _archive) ...groups.archived.map(_tile),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _folder(HubFolder folder, int count, bool searching) => Row(
    children: [
      Expanded(
        child: HubGroupHeader(
          key: ValueKey('hub-folder-${folder.id}'),
          label: folder.name.isEmpty ? 'Папка' : folder.name,
          count: count,
          color: hubFolderColors[folder.color]!,
          open: searching || !folder.collapsed,
          onTap: () => widget.cubit.saveLayout(
            widget.state.layout.replace(
              folder.copyWith(collapsed: !folder.collapsed),
            ),
          ),
        ),
      ),
      IconButton(
        tooltip: 'Действия с папкой',
        onPressed: () => showHubFolderMenu(context, widget.cubit, folder),
        icon: const AppIcon(Icons.more_horiz_rounded, size: 20),
      ),
    ],
  );

  Widget _tile(HubProject project) => _ProjectTile(
    key: ValueKey('hub-project-${project.id}'),
    project: project,
    onTap: () => widget.onOpen(project),
    onMenu: canArrangeHubProject(project)
        ? () => showHubProjectMenu(context, widget.cubit, project)
        : null,
  );
}

class _ProjectTile extends StatelessWidget {
  const _ProjectTile({
    super.key,
    required this.project,
    required this.onTap,
    this.onMenu,
  });

  final HubProject project;
  final VoidCallback onTap;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final color = hubStageColors[project.stage]!;
    return HubPanel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  project.name.isEmpty ? 'Без проекта' : project.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (onMenu case final onMenu?)
                IconButton(
                  tooltip: 'Действия с проектом',
                  onPressed: onMenu,
                  icon: const AppIcon(Icons.more_horiz_rounded, size: 20),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              AppTag(label: project.stage.label, color: color, dot: true),
              if (project.overdue > 0)
                AppTag(label: 'Просрочено: ${project.overdue}', color: hubRed),
              if (project.nextDue case final due?)
                AppTag(
                  label: 'Срок ${hubDate(due)}',
                  color: hubGray,
                  icon: Icons.event_outlined,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    value: project.total == 0
                        ? 0
                        : (project.done / project.total).clamp(0, 1),
                    color: hubGreen,
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.08),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              AppHint('${project.done} из ${project.total}'),
            ],
          ),
        ],
      ),
    );
  }
}
