import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../admin_ui.dart';
import '../bloc/user_card_cubit.dart';
import 'project_entries_sheet.dart';
import 'project_picker.dart';

enum _ProjectsAction { partner, transfer, clear }

class UserProjectsTab extends StatefulWidget {
  const UserProjectsTab({super.key});

  @override
  State<UserProjectsTab> createState() => _UserProjectsTabState();
}

class _UserProjectsTabState extends State<UserProjectsTab> {
  final _search = TextEditingController();
  String _query = '';
  ProjectStatus _status = ProjectStatus.active;

  UserCardCubit get _cubit => context.read();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _report(Future<String?> change, String success) async {
    final error = await change;
    if (mounted) context.showAppMessage(error ?? success);
  }

  Future<void> _reload() =>
      Future.wait([_cubit.loadProjects(), _cubit.loadHours()]);

  Future<void> _add() async {
    final id = await pickProject(
      context,
      title: 'Подключить к проекту',
      projects: _cubit.state.projects.available,
    );
    if (id == null || !mounted) return;
    await _report(_cubit.addProjects([id]), 'Проект подключён');
  }

  Future<void> _remove(AdminProject project) async {
    final confirmed = await showAppConfirmSheet(
      context: context,
      title: 'Убрать из проекта?',
      message:
          '${project.label}. Записанные часы останутся, но списывать новые '
          'будет нельзя.',
      confirmLabel: 'Убрать',
      icon: Icons.folder_off_outlined,
      danger: true,
    );
    if (confirmed) {
      await _report(_cubit.removeProject(project.id), 'Доступ убран');
    }
  }

  Future<void> _more() async {
    final projects = _cubit.state.projects;
    final action = await showAppActionSheet<_ProjectsAction>(
      context: context,
      title: 'Доступ к проектам',
      subtitle: _cubit.state.user?.title,
      actions: [
        AppSheetActionItem(
          value: _ProjectsAction.partner,
          icon: Icons.handshake_outlined,
          label: 'Подключить проекты партнёра',
          hint: 'Все активные проекты сразу',
          enabled: projects.partners.isNotEmpty,
        ),
        AppSheetActionItem(
          value: _ProjectsAction.transfer,
          icon: Icons.swap_horiz_rounded,
          label: 'Перенос часов без доступа',
          hint: projects.canTransfer
              ? 'Разрешён. Нажмите, чтобы запретить'
              : 'Запрещён. Нажмите, чтобы разрешить',
          selected: projects.canTransfer,
        ),
        AppSheetActionItem(
          value: _ProjectsAction.clear,
          icon: Icons.folder_off_outlined,
          label: 'Убрать из всех проектов',
          enabled: projects.assignedIds.isNotEmpty,
          danger: true,
          separated: true,
        ),
      ],
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _ProjectsAction.partner:
        await _addPartnerProjects();
      case _ProjectsAction.transfer:
        final enabled = !projects.canTransfer;
        await _report(
          _cubit.setTransferWithoutAccess(enabled),
          enabled ? 'Перенос часов разрешён' : 'Перенос часов запрещён',
        );
      case _ProjectsAction.clear:
        final confirmed = await showAppConfirmSheet(
          context: context,
          title: 'Убрать из всех проектов?',
          message:
              'Сотрудник потеряет доступ к проектам: '
              '${projects.assignedIds.length}.',
          confirmLabel: 'Убрать',
          icon: Icons.folder_off_outlined,
          danger: true,
        );
        if (confirmed) {
          await _report(_cubit.setProjectAccess(const []), 'Доступ убран');
        }
    }
  }

  Future<void> _addPartnerProjects() async {
    final projects = _cubit.state.projects;
    final partner = await showAppSearchSheet<AdminPartner>(
      context: context,
      title: 'Проекты партнёра',
      icon: Icons.handshake_outlined,
      searchHint: 'Имя партнёра',
      emptyText: 'Партнёры не найдены',
      search: (query) {
        final names = searchText([
          for (final partner in projects.partners) partner.name,
        ], query).toSet();
        return [
          for (final partner in projects.partners)
            if (names.contains(partner.name)) partner,
        ];
      },
      itemBuilder: (_, partner, onTap) {
        final count = partnerProjectIds(projects.catalog, partner.id).length;
        return AppSheetAction(
          icon: Icons.person_outline_rounded,
          label: partner.name,
          hint: 'Активных проектов: $count',
          onTap: onTap,
        );
      },
    );
    if (partner == null || !mounted) return;
    final active = partnerProjectIds(projects.catalog, partner.id);
    final assigned = projects.assignedIds.toSet();
    final missing = [
      for (final id in active)
        if (!assigned.contains(id)) id,
    ];
    if (missing.isEmpty) {
      context.showAppMessage(
        active.isEmpty
            ? '${partner.name}: активных проектов нет'
            : 'Все проекты партнёра уже подключены',
      );
      return;
    }
    final confirmed = await showAppConfirmSheet(
      context: context,
      title: 'Подключить проекты партнёра?',
      message:
          '${partner.name}. Будет добавлено проектов: ${missing.length} '
          'из ${active.length}.',
      confirmLabel: 'Подключить',
      icon: Icons.handshake_outlined,
    );
    if (confirmed) {
      await _report(
        _cubit.addProjects(missing),
        'Подключено проектов: ${missing.length}',
      );
    }
  }

  Future<void> _pickPeriod() async {
    final current = _cubit.state.hours.span;
    final span = await showAppActionSheet<PeriodSpan>(
      context: context,
      icon: Icons.date_range_rounded,
      caption: 'Часы по проектам',
      title: 'Период',
      actions: [
        for (final span in PeriodSpan.values)
          AppSheetActionItem(
            value: span,
            icon: Icons.calendar_today_rounded,
            label: span.label,
            selected: span == current,
          ),
      ],
    );
    if (span != null) await _cubit.showPeriod(span);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<UserCardCubit, UserCardState>(
        builder: (context, state) {
          final projects = state.projects;
          final editable = _cubit.access.canManageProjects && projects.loaded;
          return Column(
            children: [
              const SizedBox(height: 10),
              PageGutter(
                child: Row(
                  children: [
                    Expanded(
                      child: AppSearchField(
                        controller: _search,
                        hint: 'Проект или клиент',
                        onChanged: (query) => setState(() => _query = query),
                      ),
                    ),
                    if (editable) ...[
                      const SizedBox(width: 8),
                      AppToolButton(
                        icon: Icons.more_horiz_rounded,
                        tooltip: 'Ещё',
                        onPressed: _more,
                      ),
                      const SizedBox(width: 8),
                      AppToolButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Подключить к проекту',
                        filled: true,
                        busy: projects.saving,
                        onPressed: _add,
                      ),
                    ],
                  ],
                ),
              ),
              ProgressSlot(
                active:
                    (projects.loading && projects.loaded) ||
                    (state.hours.loading && projects.loaded),
              ),
              Expanded(
                child: RefreshIndicator.adaptive(
                  onRefresh: _reload,
                  child: _list(context, state, editable),
                ),
              ),
            ],
          );
        },
      );

  Widget _list(BuildContext context, UserCardState state, bool editable) {
    final projects = state.projects;
    final hours = state.hours;
    final assigned = projects.assigned;
    final shown = searchProjects(projectsByStatus(assigned, _status), _query);
    final gutter = PageInsets.gutterOf(context);
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(gutter, 2, gutter, 10),
          sliver: SliverList.list(
            children: [
              if (projects.error != null)
                AppErrorBanner(projects.error!, onRetry: _cubit.loadProjects),
              if (hours.error != null)
                AppErrorBanner(
                  'Часы не загрузились: ${hours.error}',
                  onRetry: _cubit.loadHours,
                ),
              if (projects.loaded) ...[
                _Period(
                  hours: hours,
                  onMove: _cubit.movePeriod,
                  onPick: _pickPeriod,
                ),
                const SizedBox(height: 10),
                _statuses(assigned, gutter),
              ],
            ],
          ),
        ),
        if (!projects.loaded && projects.loading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(top: 60),
              child: Center(child: AppSpinner()),
            ),
          )
        else if (projects.loaded && shown.isEmpty)
          SliverToBoxAdapter(child: _empty(assigned, editable))
        else if (projects.loaded)
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            sliver: SliverList.separated(
              itemCount: shown.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, index) => _tile(shown[index], hours, editable),
            ),
          ),
        SliverToBoxAdapter(
          child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom),
        ),
      ],
    );
  }

  Widget _statuses(List<AdminProject> assigned, double gutter) => EdgeBleed(
    extent: gutter,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: Row(
        children: [
          for (final status in ProjectStatus.values) ...[
            _StatusChip(
              label:
                  '${status.label} ${projectsByStatus(assigned, status).length}',
              selected: _status == status,
              onTap: () => setState(() => _status = status),
            ),
            if (status != ProjectStatus.values.last) const SizedBox(width: 8),
          ],
        ],
      ),
    ),
  );

  Widget _tile(AdminProject project, HoursSection hours, bool editable) {
    final spent = hours.byProject[project.id] ?? 0;
    return _ProjectTile(
      key: ValueKey(project.id),
      project: project,
      hours: hours.loading ? null : spent,
      onTap: spent > 0
          ? () => showProjectEntriesSheet(
              context,
              project: project,
              period: periodTitle(hours.anchor, hours.span),
            )
          : null,
      onRemove: editable ? () => _remove(project) : null,
    );
  }

  Widget _empty(List<AdminProject> assigned, bool editable) {
    if (assigned.isEmpty) {
      return AppEmptyState(
        icon: Icons.folder_open_rounded,
        title: 'Проектов пока нет',
        text:
            'Без доступа к проекту сотрудник не может списывать на него '
            'время.',
        action: editable
            ? FilledButton(
                onPressed: _add,
                style: appButtonStyle,
                child: const Text('Подключить к проекту'),
              )
            : null,
      );
    }
    return AppEmptyState(
      icon: Icons.search_off_rounded,
      title: _query.trim().isEmpty ? 'Здесь пусто' : 'Ничего не нашли',
      text: 'Попробуйте другой фильтр или запрос.',
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: 0.12)
            : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selected
                ? scheme.primary.withValues(alpha: 0.4)
                : scheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Period extends StatelessWidget {
  const _Period({
    required this.hours,
    required this.onMove,
    required this.onPick,
  });

  final HoursSection hours;
  final ValueChanged<int> onMove;
  final VoidCallback onPick;

  Widget _arrow(IconData icon, String tooltip, int step) => IconButton(
    onPressed: hours.span == PeriodSpan.all ? null : () => onMove(step),
    tooltip: tooltip,
    icon: AppIcon(icon),
  );

  @override
  Widget build(BuildContext context) => AdminCard(
    padding: EdgeInsets.zero,
    child: Row(
      children: [
        _arrow(Icons.chevron_left_rounded, 'Предыдущий период', -1),
        Expanded(
          child: InkWell(
            onTap: onPick,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Text(
                    periodTitle(hours.anchor, hours.span),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: adminTitleStyle(context),
                  ),
                  Text(
                    hours.loading
                        ? 'Считаем часы…'
                        : 'Списано ${formatHours(hours.total)}',
                    style: adminNoteStyle(context),
                  ),
                ],
              ),
            ),
          ),
        ),
        _arrow(Icons.chevron_right_rounded, 'Следующий период', 1),
      ],
    ),
  );
}

class _ProjectTile extends StatelessWidget {
  const _ProjectTile({
    super.key,
    required this.project,
    required this.hours,
    required this.onTap,
    required this.onRemove,
  });

  final AdminProject project;
  final double? hours;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spent = hours;
    return AdminCard(
      onTap: onTap,
      padding: EdgeInsets.fromLTRB(14, 10, onRemove == null ? 14 : 2, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  project.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: adminTitleStyle(context),
                ),
                const SizedBox(height: 1),
                Text(
                  [
                    if (project.client.isNotEmpty) project.client,
                    if (!project.active) 'архивный',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: adminNoteStyle(context),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            spent == null ? '' : formatHours(spent),
            style: adminTitleStyle(context).copyWith(
              color: (spent ?? 0) > 0
                  ? scheme.primary
                  : scheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ),
          if (onRemove != null)
            IconButton(
              onPressed: onRemove,
              tooltip: 'Убрать из проекта',
              icon: AppIcon(
                Icons.close_rounded,
                size: 19,
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
