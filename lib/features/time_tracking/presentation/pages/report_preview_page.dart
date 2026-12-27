import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../auth/domain/entities/user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/time_entry.dart';
import '../../domain/entities/timesheet_project_option.dart';
import '../../domain/entities/tt_report_entry.dart';
import '../../domain/entities/tt_report_filters.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/repositories/tt_settings_repository.dart';
import '../../domain/timesheet_description.dart';
import '../../domain/tt_access.dart';
import '../../domain/tt_report_logic.dart';
import '../../domain/tt_report_period.dart';
import '../bloc/tt_report_preview_cubit.dart';
import '../tt_report_ui.dart';
import '../widgets/timesheet_entry_editor_sheet.dart';
import '../widgets/tt_entry_log_sheet.dart';
import '../widgets/tt_preview_footer.dart';
import '../widgets/tt_preview_sheets.dart';
import '../widgets/tt_report_controls.dart';
import '../widgets/tt_report_entry_card.dart';
import '../widgets/tt_report_row_card.dart';
import '../widgets/tt_report_user_picker_sheet.dart';

class ReportPreviewRequest {
  const ReportPreviewRequest({required this.args, this.onChanged});

  final TtReportPreviewArgs args;
  final VoidCallback? onChanged;
}

class ReportPreviewPage extends StatefulWidget {
  const ReportPreviewPage({
    super.key,
    required this.reports,
    required this.tracking,
    required this.settings,
    this.request,
    this.today,
    this.user,
    this.save = saveTtReportFile,
  });

  final TtReportsRepository reports;
  final TimeTrackingRepository tracking;
  final TtSettingsRepository settings;
  final ReportPreviewRequest? request;
  final DateTime? today;
  final User? user;
  final TtReportFileSaver save;

  @override
  State<ReportPreviewPage> createState() => _ReportPreviewPageState();
}

class _ReportPreviewPageState extends State<ReportPreviewPage> {
  late final TtReportPreviewCubit _cubit;
  final _search = TextEditingController();
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthBloc?>()?.state;
    final today = widget.today ?? DateTime.now();
    _cubit = TtReportPreviewCubit(
      reports: widget.reports,
      tracking: widget.tracking,
      settings: widget.settings,
      args:
          widget.request?.args ??
          TtReportPreviewArgs(filters: TtReportFilters(anchor: today)),
      today: today,
      user: widget.user ?? (auth is AuthAuthenticated ? auth.user : null),
    );
    unawaited(_cubit.start());
  }

  @override
  void dispose() {
    unawaited(_cubit.close());
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickProject() async {
    final project = await pickTtPreviewProject(context, _cubit.projectOptions);
    if (project != null && mounted) await _cubit.selectProject(project);
  }

  Future<void> _filter() async {
    final state = _cubit.state;
    final next = await showTtPreviewFilters(
      context,
      users: state.users,
      teams: state.teams,
      userIds: state.filters.userIds,
      teamId: state.teamId,
      project: state.project,
      loadProjects: _cubit.args.periodLocked ? null : _cubit.projectOptions,
    );
    if (next == null || !mounted) return;
    await _cubit.applyScope(
      userIds: next.userIds,
      teamId: next.teamId,
      project: next.project,
    );
  }

  Future<void> _more() async {
    final state = _cubit.state;
    final action = await pickTtPreviewAction(
      context,
      showsEntries: state.showsEntries,
      detailed: state.detailed,
    );
    if (action == null || !mounted) return;
    switch (action) {
      case TtPreviewAction.view:
        _cubit.toggleDetailed();
      case TtPreviewAction.xlsx:
        await exportTtReport(
          context,
          _cubit.export(TtExportFormat.xlsx),
          widget.save,
        );
      case TtPreviewAction.csv:
        await exportTtReport(
          context,
          _cubit.export(TtExportFormat.csv),
          widget.save,
        );
    }
  }

  Future<List<TimesheetProjectOption>?> _projectsOf(int userId) async {
    if (_opening) return null;
    _opening = true;
    try {
      final result = await widget.tracking.loadTimesheetProjects(
        authUserId: userId,
      );
      if (!mounted) return null;
      final projects = result.getOrElse(() => const []);
      final failure = result.fold((failure) => failure, (_) => null);
      if (failure == null) return projects;
      context.showAppMessage(failure.message);
      return null;
    } finally {
      _opening = false;
    }
  }

  Future<void> _add() async {
    final user = _cubit.user;
    if (user == null) return;
    var owner = user.id;
    if (canOverrideWeeklyLock(user) && _cubit.state.users.isNotEmpty) {
      final picked = await pickTtReportUser(
        context,
        users: _cubit.state.users,
        title: 'Кому добавить запись',
      );
      if (picked == null || !mounted) return;
      owner = picked;
    }
    final projects = await _projectsOf(owner);
    if (projects == null || !mounted) return;
    final range = _cubit.state.filters.range;
    final today = ttIsoDate(_cubit.today);
    final inRange =
        today.compareTo(range.dateFrom) >= 0 &&
        today.compareTo(range.dateTo) <= 0;
    final date = inRange ? today : range.dateTo;
    final project = _cubit.state.project;
    final draft = await showTimesheetEntryEditor(
      context: context,
      projects: projects,
      cloneFrom: project == null
          ? null
          : TimeEntry(
              id: '',
              authUserId: owner,
              workDate: date,
              durationSeconds: 0,
              isBillable: true,
              projectId: project.id,
              projectName: project.name,
            ),
      defaultWorkDate: date,
      loadTasks: widget.tracking.listProjectTasks,
      timerAlreadyRunning: true,
    );
    if (draft == null || !mounted) return;
    await _cubit.addEntry(
      owner,
      CreateTimeEntryParams(
        workDate: draft.workDate,
        durationSeconds: draft.durationSeconds,
        isBillable: draft.isBillable,
        projectId: draft.projectId,
        taskId: draft.taskId,
        description: TimesheetDescription.build(draft.taskName, draft.notes),
      ),
    );
  }

  Future<void> _edit(TtReportEntry entry) async {
    final projects = await _projectsOf(entry.authUserId);
    if (projects == null || !mounted) return;
    final source = ttEntryToTimeEntry(entry);
    final draft = await showTimesheetEntryEditor(
      context: context,
      projects: projects,
      initial: source,
      loadTasks: widget.tracking.listProjectTasks,
      timerAlreadyRunning: true,
    );
    if (draft == null || !mounted) return;
    final sameTime =
        draft.durationSeconds ~/ 60 == source.durationSeconds ~/ 60;
    await _cubit.saveEntry(
      entry,
      PatchTimeEntryParams(
        entryId: entry.id,
        workDate: draft.workDate,
        durationSeconds: sameTime ? null : draft.durationSeconds,
        isBillable: draft.isBillable,
        projectId: draft.projectId,
        taskId: draft.taskId,
        description:
            TimesheetDescription.build(draft.taskName, draft.notes) ?? '',
      ),
    );
  }

  Future<void> _openEntry(TtReportEntry entry) async {
    final user = _cubit.user;
    final action = await pickTtEntryAction(
      context,
      entry: entry,
      lock: ttEntryLockReason(entry, user, now: _cubit.today),
      canReassign: canOverrideWeeklyLock(user),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case TtEntryAction.edit:
        await _edit(entry);
      case TtEntryAction.duplicate:
        final date = await showAppDatePicker(
          context: context,
          initialDate: ttParseIsoDate(entry.workDate) ?? _cubit.today,
          firstDate: DateTime(2000),
          lastDate: DateTime(_cubit.today.year + 1, 12, 31),
          helpText: 'Дата копии',
        );
        if (date != null) {
          await _cubit.duplicateEntry(entry, ttIsoDate(date));
        }
      case TtEntryAction.reassign:
        final id = await pickTtReportUser(
          context,
          users: [
            for (final u in _cubit.state.users)
              if (u.id != entry.authUserId) u,
          ],
          title: 'Передать запись',
        );
        if (id != null) await _cubit.reassignEntry(entry, id);
      case TtEntryAction.color:
        await _color(entry);
      case TtEntryAction.delete:
        final ok = await showAppConfirmSheet(
          context: context,
          icon: Icons.delete_outline_rounded,
          title: 'Удалить запись?',
          message:
              '${entry.employeeName}, '
              '${ttFormatShortIso(entry.workDate, withYear: true)}, '
              '${ttFormatHours(entry.hours)}',
          confirmLabel: 'Удалить',
          danger: true,
        );
        if (ok) await _cubit.deleteEntry(entry);
    }
  }

  Future<void> _color(TtReportEntry entry) async {
    final state = _cubit.state;
    final choice = await pickTtScopeColor(
      context,
      selected: entry.scopeColor,
      names: state.scopes,
      canName: state.project != null,
    );
    if (choice == null || !mounted) return;
    if (choice.rename) {
      final name = await showAppTextPromptSheet(
        context: context,
        caption: 'Цвет записи',
        title: 'Название цвета',
        hint: 'Например, судебные заседания',
        confirmLabel: 'Сохранить',
        initialValue: state.scopes[choice.color] ?? '',
        minLines: 1,
        maxLines: 1,
        maxLength: 120,
      );
      if (name != null) await _cubit.nameScope(choice.color, name);
      return;
    }
    await _cubit.colorEntry(entry, choice.color.isEmpty ? null : choice.color);
  }

  Future<void> _submit() async {
    final project = _cubit.state.project;
    if (project == null) return;
    final range = _cubit.state.filters.range;
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.send_outlined,
      caption: 'Согласование',
      title: 'Отправить отчёт на согласование?',
      message:
          '${project.name}\n${ttPeriodLabel(range.dateFrom, range.dateTo)}\n\n'
          'Отчёт уйдёт партнёрам проекта на проверку и подпись.',
      confirmLabel: 'Отправить',
    );
    if (ok) await _cubit.submit(project);
  }

  Future<void> _sign() async {
    final review = _cubit.state.review;
    if (review == null) return;
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.draw_outlined,
      caption: 'Согласование',
      title: 'Подписать отчёт?',
      message:
          '${review.displayTitle}\n'
          '${ttPeriodLabel(review.dateFrom, review.dateTo)}',
      confirmLabel: 'Подписать',
    );
    if (ok) await _cubit.sign();
  }

  void _notify(BuildContext context, TtReportPreviewState state) {
    if (state.changes > 0) widget.request?.onChanged?.call();
    if (state.message case final text?) context.showAppMessage(text);
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<TtReportPreviewCubit, TtReportPreviewState>(
        bloc: _cubit,
        listenWhen: (a, b) => a.messageId != b.messageId,
        listener: _notify,
        builder: (context, state) => Material(
          type: MaterialType.transparency,
          child: ResponsivePageBody(
            edgeToEdge: true,
            top: 0,
            child: Column(
              children: [
                SizedBox(
                  height: 2,
                  child: state.busy
                      ? const LinearProgressIndicator(minHeight: 2)
                      : null,
                ),
                _toolbar(state),
                Expanded(child: _list(state)),
                if (!state.loading && state.error == null)
                  TtPreviewFooter(
                    state: state,
                    stage: ttReviewStage(state.review, _cubit.user),
                    onSubmit:
                        hasFullTimeTrackingTabs(_cubit.user) &&
                            !_cubit.args.readOnly
                        ? _submit
                        : null,
                    onSign: _sign,
                    onPickProject: _pickProject,
                  ),
              ],
            ),
          ),
        ),
      );

  Widget _list(TtReportPreviewState state) {
    final ready = !state.loading && state.error == null;
    final entries = ready && state.showsEntries
        ? state.visibleEntries
        : const <TtReportEntry>[];
    final rows = ready && !state.showsEntries
        ? state.visibleRows
        : const <TtReportRow>[];
    final hours = <String, double>{};
    for (final e in entries) {
      if (!e.isVoided) hours[e.workDate] = (hours[e.workDate] ?? 0) + e.hours;
    }
    final people = TtPeople({for (final u in state.users) u.id: u});
    return RefreshIndicator.adaptive(
      onRefresh: _cubit.load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
        itemCount: 1 + entries.length + rows.length,
        itemBuilder: (_, i) {
          if (i == 0) return _header(state, entries.length + rows.length);
          if (rows.isNotEmpty) return _row(rows[i - 1], state, people);
          final entry = entries[i - 1];
          final newDay = i == 1 || entries[i - 2].workDate != entry.workDate;
          final editable =
              !_cubit.args.readOnly && !entry.isAggregate && !state.busy;
          return Column(
            key: ValueKey(entry.key),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (newDay && entry.workDate.isNotEmpty)
                _DayTitle(
                  date: entry.workDate,
                  hours: hours[entry.workDate] ?? 0,
                ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TtReportEntryCard(
                  entry: entry,
                  people: people,
                  detailed: state.detailed,
                  duplicate: state.duplicates.contains(entry.key),
                  scopeName: state.scopes[entry.scopeColor] ?? '',
                  onTap: editable ? () => _openEntry(entry) : null,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(TtReportRow row, TtReportPreviewState state, TtPeople people) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TtReportRowCard(
          type: state.filters.type,
          row: row,
          people: people,
          onPerson: (person) => showTtEntryLog(
            context,
            person: person,
            people: people,
            title: row.title,
          ),
        ),
      );

  Widget _toolbar(TtReportPreviewState state) {
    final args = _cubit.args;
    final filters = state.filters;
    final count =
        (filters.userIds.isEmpty ? 0 : 1) +
        (state.teamId.isEmpty ? 0 : 1) +
        (state.project == null || args.periodLocked ? 0 : 1);
    final canAdd = state.showsEntries && !args.readOnly && _cubit.user != null;
    final period = args.periodLocked
        ? _LockedScope(args: args)
        : TtReportPeriodBar(
            filters: filters,
            today: _cubit.today,
            onChanged: _cubit.apply,
          );
    final tools = Row(
      children: [
        Expanded(
          child: AppSearchField(
            controller: _search,
            hint: 'Поиск',
            onChanged: _cubit.search,
          ),
        ),
        const SizedBox(width: 8),
        AppToolButton(
          icon: Icons.tune_rounded,
          tooltip: 'Фильтры',
          badge: count,
          onPressed: _filter,
        ),
        const SizedBox(width: 8),
        AppToolButton(
          icon: Icons.more_horiz_rounded,
          tooltip: 'Действия',
          onPressed: _more,
        ),
        if (canAdd) ...[
          const SizedBox(width: 8),
          AppToolButton(
            icon: Icons.add_rounded,
            tooltip: 'Добавить запись',
            filled: true,
            onPressed: _add,
          ),
        ],
      ],
    );
    final chips = [
      if (!args.periodLocked)
        if (state.project case final project?)
          _ScopeChip(
            icon: Icons.folder_outlined,
            label: project.name,
            onTap: _pickProject,
            onClear: () => _cubit.selectProject(null),
          ),
      if (state.clientId.isNotEmpty)
        _ScopeChip(
          icon: Icons.business_outlined,
          label: state.clientName,
          onClear: _cubit.clearClient,
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (box.maxWidth >= 600)
              Row(
                children: [
                  Expanded(child: period),
                  const SizedBox(width: 8),
                  Expanded(child: tools),
                ],
              )
            else ...[
              period,
              const SizedBox(height: 8),
              tools,
            ],
            if (chips.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: chips),
            ],
          ],
        ),
      ),
    );
  }

  Widget _header(TtReportPreviewState state, int count) {
    final args = _cubit.args;
    final searching = state.search.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (args.readOnly)
          const _Note(
            icon: Icons.lock_outline_rounded,
            color: ttReportGreen,
            text: 'Отчёт подтверждён партнёрами, записи нельзя менять',
          ),
        if (state.duplicates.isNotEmpty)
          const _Note(
            icon: Icons.copy_all_rounded,
            color: ttReportAmber,
            text:
                'Есть похожие записи с меткой «Дубль»: совпадают дата, '
                'сотрудник, задача, описание, часы и сумма',
          ),
        if (state.truncated)
          const _Note(
            icon: Icons.info_outline_rounded,
            color: ttReportBlue,
            text:
                'Показаны не все записи. Выберите проект или сократите период',
          ),
        if (state.loading)
          const TtLoadingBlock()
        else if (state.error != null)
          TtReportFailure(text: state.error!, onRetry: _cubit.load)
        else if (count == 0)
          AppEmptyState(
            icon: searching
                ? Icons.search_off_rounded
                : Icons.event_busy_outlined,
            title: searching ? 'Ничего не найдено' : 'Записей нет',
            text: searching
                ? 'Измените запрос или сбросьте поиск'
                : 'За выбранный период данных нет',
          ),
      ],
    );
  }
}

class _LockedScope extends StatelessWidget {
  const _LockedScope({required this.args});

  final TtReportPreviewArgs args;

  @override
  Widget build(BuildContext context) {
    final range = args.filters.range;
    return TtReportSurface(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            args.projectName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.3,
              fontWeight: FontWeight.w700,
            ),
          ),
          AppHint(
            [
              ttPeriodLabel(range.dateFrom, range.dateTo),
              if (args.clientName.isNotEmpty) args.clientName,
            ].join(' · '),
          ),
        ],
      ),
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.icon,
    required this.label,
    required this.onClear,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onClear;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primary.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 2, 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(icon, size: 16, color: scheme.primary),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Tooltip(
            message: 'Убрать фильтр',
            child: InkWell(
              onTap: onClear,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: AppIcon(
                  Icons.close_rounded,
                  size: 17,
                  color: scheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayTitle extends StatelessWidget {
  const _DayTitle({required this.date, required this.hours});

  final String date;
  final double hours;

  static const _days = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];

  @override
  Widget build(BuildContext context) {
    final day = ttParseIsoDate(date);
    final weekday = day == null ? '' : ', ${_days[day.weekday - 1]}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${ttFormatShortIso(date, withYear: true)}$weekday',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
          AppHint(ttFormatHours(hours)),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ink = context.readableInk(color);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, size: 18, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
