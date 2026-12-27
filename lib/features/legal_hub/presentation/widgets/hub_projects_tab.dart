import 'package:flutter/material.dart';

import '../../../../core/auth/org_roles.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../bloc/hub_cubit.dart';
import '../hub_ui.dart';

class HubProjectsTab extends StatefulWidget {
  const HubProjectsTab({
    super.key,
    required this.state,
    required this.onRefresh,
    required this.onOpen,
  });

  final HubState state;
  final Future<void> Function() onRefresh;
  final ValueChanged<HubProject> onOpen;

  @override
  State<HubProjectsTab> createState() => _HubProjectsTabState();
}

class _HubProjectsTabState extends State<HubProjectsTab> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final words = normalizeOrgRoleKey(_search.text).split(' ');
    final projects = [
      for (final project in state.stats.projects)
        if (words.every(normalizeOrgRoleKey(project.name).contains)) project,
    ];
    return Column(
      children: [
        PageGutter(
          child: AppSearchField(
            controller: _search,
            hint: 'Проект или клиент',
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: 10),
        if (state.teamError case final error?)
          PageGutter(child: AppErrorBanner(error, onRetry: widget.onRefresh)),
        Expanded(
          child: RefreshIndicator.adaptive(
            onRefresh: widget.onRefresh,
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
                for (final project in projects)
                  _ProjectTile(
                    key: ValueKey('hub-project-${project.id}'),
                    project: project,
                    onTap: () => widget.onOpen(project),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProjectTile extends StatelessWidget {
  const _ProjectTile({super.key, required this.project, required this.onTap});

  final HubProject project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = hubStageColors[project.stage]!;
    return HubPanel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            project.name.isEmpty ? 'Без проекта' : project.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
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
