import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/domain/admin_logic.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/tt_projects_logic.dart';
import '../bloc/tt_project_cubit.dart';
import '../projects_env.dart';
import '../tt_projects_ui.dart';
import '../widgets/tt_project_dashboard.dart';
import 'tt_project_form_page.dart';

enum _Action {
  edit,
  pause,
  resume,
  archive,
  restore,
  duplicate,
  repeats,
  delete,
}

class ProjectDetailPage extends StatelessWidget {
  const ProjectDetailPage({
    super.key,
    required this.projectId,
    this.clientId,
    required this.env,
    required this.canManage,
    required this.canSeeInvoices,
  });

  final String projectId;
  final String? clientId;
  final ProjectsEnv env;
  final bool canManage;
  final bool canSeeInvoices;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        TtProjectCubit(env, projectId: projectId, clientId: clientId)..load(),
    child: _ProjectView(
      env: env,
      canManage: canManage,
      canSeeInvoices: canSeeInvoices,
    ),
  );
}

class _ProjectView extends StatefulWidget {
  const _ProjectView({
    required this.env,
    required this.canManage,
    required this.canSeeInvoices,
  });

  final ProjectsEnv env;
  final bool canManage;
  final bool canSeeInvoices;

  @override
  State<_ProjectView> createState() => _ProjectViewState();
}

class _ProjectViewState extends State<_ProjectView> {
  TtProjectCubit get _cubit => context.read();

  void _leave() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.timeTracking);

  Future<void> _edit(ProjectInfo project) async {
    final saved = await openProjectForm(context, widget.env, project);
    if (saved && mounted) await _cubit.load();
  }

  Future<void> _menu(ProjectInfo project) async {
    final state = projectState(project, widget.env.now());
    final action = await showAppActionSheet<_Action>(
      context: context,
      icon: Icons.folder_outlined,
      caption: 'Проект',
      title: project.name,
      actions: [
        const AppSheetActionItem(
          value: _Action.edit,
          icon: Icons.edit_outlined,
          label: 'Изменить',
        ),
        if (state == ProjectState.active)
          const AppSheetActionItem(
            value: _Action.pause,
            icon: Icons.pause_circle_outline_rounded,
            label: 'Поставить на паузу',
          ),
        if (state == ProjectState.paused)
          const AppSheetActionItem(
            value: _Action.resume,
            icon: Icons.play_circle_outline_rounded,
            label: 'Снять с паузы',
          ),
        const AppSheetActionItem(
          value: _Action.duplicate,
          icon: Icons.copy_rounded,
          label: 'Создать копию',
        ),
        const AppSheetActionItem(
          value: _Action.repeats,
          icon: Icons.difference_outlined,
          label: 'Дубликаты записей',
          hint: 'Найти повторы времени и убрать их в архив',
        ),
        if (state == ProjectState.archived)
          const AppSheetActionItem(
            value: _Action.restore,
            icon: Icons.unarchive_outlined,
            label: 'Вернуть из архива',
          )
        else
          const AppSheetActionItem(
            value: _Action.archive,
            icon: Icons.archive_outlined,
            label: 'В архив',
          ),
        AppSheetActionItem(
          value: _Action.delete,
          icon: Icons.delete_outline_rounded,
          label: 'Удалить',
          hint: project.deletable ? null : 'В проекте есть записи времени',
          enabled: project.deletable,
          danger: true,
          separated: true,
        ),
      ],
    );
    if (action != null && mounted) await _run(project, action);
  }

  Future<bool> _confirm(
    IconData icon,
    String title,
    String message,
    String label, {
    bool danger = false,
  }) => showAppConfirmSheet(
    context: context,
    icon: icon,
    title: title,
    message: message,
    confirmLabel: label,
    danger: danger,
  );

  Future<void> _openRepeats(ProjectInfo project) async {
    final period = _cubit.state.period;
    await context.push<void>(
      AppRoutes.projectDuplicatesPath(
        project.id,
        clientId: project.clientId,
        from: period.from,
        to: period.to,
      ),
    );
    if (mounted) await _cubit.load();
  }

  Future<void> _run(ProjectInfo project, _Action action) async {
    if (action == _Action.repeats) return _openRepeats(project);
    final name = '«${project.name}»';
    final confirmed = switch (action) {
      _Action.edit || _Action.resume || _Action.repeats => true,
      _Action.pause => await _confirm(
        Icons.pause_circle_outline_rounded,
        'Поставить на паузу?',
        'В проект $name нельзя будет записывать время, пока он на паузе.',
        'На паузу',
      ),
      _Action.archive => await _confirm(
        Icons.archive_outlined,
        'Отправить в архив?',
        'В проект $name нельзя будет записывать время. Прежние записи '
            'и счета сохранятся.',
        'В архив',
      ),
      _Action.restore => await _confirm(
        Icons.unarchive_outlined,
        'Вернуть из архива?',
        'Проект $name снова станет активным, дата окончания очистится.',
        'Вернуть',
      ),
      _Action.duplicate => await _confirm(
        Icons.copy_rounded,
        'Создать копию?',
        project.projectRateMode
            ? 'Скопируются настройки и команда, без кода и даты окончания.'
            : 'Скопируются настройки, без кода и даты окончания. '
                  'Сотрудников и их ставки нужно будет добавить заново.',
        'Создать',
      ),
      _Action.delete => await _confirm(
        Icons.delete_outline_rounded,
        'Удалить проект?',
        'Проект $name удалится вместе с задачами. Вернуть его не получится.',
        'Удалить',
        danger: true,
      ),
    };
    if (!confirmed || !mounted) return;
    if (action == _Action.edit) return _edit(project);
    if (action == _Action.duplicate) {
      final (copy, error) = await _cubit.duplicate();
      if (!mounted) return;
      if (error != null) context.showAppMessage(error);
      if (copy != null) await openProject(context, copy);
      return;
    }
    final error = await switch (action) {
      _Action.pause => _cubit.setPaused(true),
      _Action.resume => _cubit.setPaused(false),
      _Action.archive => _cubit.setArchived(true),
      _Action.restore => _cubit.setArchived(false),
      _ => _cubit.delete(),
    };
    if (!mounted) return;
    if (error != null) {
      context.showAppMessage(error);
    } else if (action == _Action.delete) {
      context.showAppMessage('Проект удалён');
      _leave();
    }
  }

  Future<void> _pickPeriod(ProjectPeriod period) async {
    final now = widget.env.now();
    final span = await showAppActionSheet<PeriodSpan?>(
      context: context,
      icon: Icons.date_range_outlined,
      title: 'Период',
      actions: [
        for (final span in PeriodSpan.values)
          AppSheetActionItem(
            value: span,
            icon: Icons.calendar_today_outlined,
            label: periodLabel(span),
            selected: span == period.span,
          ),
      ],
    );
    if (span != null && mounted) {
      await _cubit.setPeriod(ProjectPeriod.of(span, now));
    }
  }

  Future<void> _pickDay(ProjectPeriod period, {required bool start}) async {
    final now = widget.env.now();
    final date = await showAppDatePicker(
      context: context,
      initialDate: DateTime.parse(start ? period.from : period.to),
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5, 12, 31),
      helpText: start ? 'С какого дня' : 'По какой день',
    );
    if (date == null || !mounted) return;
    final day = toIsoDay(date);
    final other = start ? period.to : period.from;
    final swapped = start ? day.compareTo(other) > 0 : day.compareTo(other) < 0;
    await _cubit.setPeriod(
      start
          ? ProjectPeriod(day, swapped ? day : other)
          : ProjectPeriod(swapped ? day : other, day),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ResponsivePageBody(
      edgeToEdge: true,
      child: BlocBuilder<TtProjectCubit, TtProjectState>(
        builder: (context, state) {
          final project = state.project;
          return Column(
            children: [
              ProgressSlot(
                active:
                    state.busy ||
                    state.dashboardLoading ||
                    (state.loading && project != null),
              ),
              Expanded(
                child: RefreshIndicator.adaptive(
                  onRefresh: _cubit.load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: PageInsets.list(context),
                    children: [
                      if (state.error case final error?)
                        AppErrorBanner(error, onRetry: _cubit.load),
                      if (project == null)
                        if (state.loading)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 48),
                            child: Center(child: AppSpinner()),
                          )
                        else
                          const SizedBox.shrink()
                      else ...[
                        _header(context, state, project),
                        const SizedBox(height: 12),
                        _period(state.period),
                        const SizedBox(height: 12),
                        if (state.dashboardError case final error?)
                          AppErrorBanner(
                            error,
                            onRetry: () => _cubit.setPeriod(state.period),
                          ),
                        if (state.dashboard case final dashboard?)
                          ProjectDashboardView(
                            project: project,
                            dashboard: dashboard,
                            showInvoices: widget.canSeeInvoices,
                          )
                        else if (!state.dashboardLoading &&
                            state.dashboardError == null)
                          const AppEmptyState(
                            icon: Icons.insights_outlined,
                            title: 'Сводки за этот период нет',
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _header(
    BuildContext context,
    TtProjectState state,
    ProjectInfo project,
  ) => AdminCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                project.name,
                style: adminTitleStyle(context).copyWith(fontSize: 18),
              ),
            ),
            if (widget.canManage) ...[
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.more_horiz_rounded,
                tooltip: 'Действия',
                onPressed: () => _menu(project),
                busy: state.busy,
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: ProjectStateTag(projectState(project, widget.env.now())),
        ),
        const SizedBox(height: 8),
        if (state.client.isNotEmpty)
          InfoLine(Icons.business_outlined, state.client),
        if (project.code.isNotEmpty) InfoLine(Icons.tag_rounded, project.code),
        InfoLine(
          Icons.payments_outlined,
          '${projectTypeLabel(project)} · ${project.currency}',
        ),
        if (project.projectRateMode)
          if (project.projectRate case final rate?)
            InfoLine(
              Icons.schedule_rounded,
              'Ставка проекта ${formatMoney(rate, project.currency)} в час',
            ),
        if (projectDates(project).isNotEmpty)
          InfoLine(Icons.event_outlined, projectDates(project)),
        if (project.notes.isNotEmpty)
          InfoLine(Icons.notes_rounded, project.notes),
      ],
    ),
  );

  Widget _period(ProjectPeriod period) => Row(
    children: [
      Expanded(
        child: AppPickerField(
          value: formatDay(period.from),
          placeholder: '',
          icon: Icons.calendar_today_rounded,
          onTap: () => _pickDay(period, start: true),
        ),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 6),
        child: Text('–'),
      ),
      Expanded(
        child: AppPickerField(
          value: formatDay(period.to),
          placeholder: '',
          icon: Icons.calendar_today_rounded,
          onTap: () => _pickDay(period, start: false),
        ),
      ),
      const SizedBox(width: 8),
      AppToolButton(
        icon: Icons.date_range_outlined,
        tooltip: 'Готовые периоды',
        onPressed: () => _pickPeriod(period),
      ),
    ],
  );
}

String periodLabel(PeriodSpan span) => switch (span) {
  PeriodSpan.week => 'Эта неделя',
  PeriodSpan.month => 'Этот месяц',
  PeriodSpan.quarter => 'Этот квартал',
  PeriodSpan.year => 'Этот год',
  PeriodSpan.all => 'За всё время',
};
