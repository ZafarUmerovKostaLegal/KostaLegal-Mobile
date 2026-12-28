import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/auth/org_roles.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/router/app_routes.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/attendance_row.dart';
import '../../domain/entities/attendance_status.dart';
import '../../domain/entities/workday_settings.dart';
import '../../domain/utils/attendance_logic.dart';
import '../../domain/utils/camera_logic.dart';
import '../attendance_env.dart';
import '../attendance_explanation_picker.dart';
import '../bloc/attendance_bloc.dart';
import '../bloc/attendance_event.dart';
import '../bloc/attendance_state.dart';
import '../bloc/camera_cubit.dart';
import '../widgets/attendance_camera_card.dart';
import '../widgets/attendance_employee_picker.dart';
import '../widgets/attendance_overview.dart';
import '../widgets/attendance_row_sheet.dart';
import '../widgets/attendance_tiles.dart';
import '../widgets/attendance_toolbar.dart';
import '../widgets/attendance_week_strip.dart';
import '../widgets/workday_settings_sheet.dart';

class AttendancePage extends StatefulWidget {
  const AttendancePage({
    super.key,
    required this.env,
    this.pickExplanation = pickAttendanceExplanation,
  });

  final AttendanceEnv env;
  final AttendanceExplanationPicker pickExplanation;

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  bool _picking = false;
  bool _exporting = false;
  late final _cameras = CameraCubit(widget.env.cameras);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthBloc>().state;
      if (auth is! AuthAuthenticated) return;
      if (!canAccessAttendance(auth.user.role, auth.user.position)) {
        context.go(AppRoutes.home);
        return;
      }
      context.read<AttendanceBloc>().add(const AttendanceStarted());
    });
  }

  @override
  void dispose() {
    _cameras.close();
    super.dispose();
  }

  AttendanceBloc get _bloc => context.read<AttendanceBloc>();

  Future<void> _refresh() async {
    try {
      await _bloc.refresh().timeout(const Duration(seconds: 20));
    } on TimeoutException {}
  }

  Future<void> _pickExplanation(String rowKey) async {
    if (_picking) return;
    _picking = true;
    try {
      final file = await widget.pickExplanation();
      if (file == null || !mounted) return;
      _bloc.add(
        AttendanceExplanationUploadRequested(
          rowKey: rowKey,
          filePath: file.path,
          fileName: file.name,
        ),
      );
    } catch (e) {
      if (mounted) _showMessage('$e');
    } finally {
      _picking = false;
    }
  }

  Future<void> _export(AttendanceState state) async {
    setState(() => _exporting = true);
    final exporter = widget.env.exporter;
    try {
      final person = state.singleEmployee
          ? state.employees
                .where((e) => e.key == state.selectedKeys.first)
                .firstOrNull
          : null;
      final file = person == null
          ? await exporter.period(
              dateFrom: state.dateFrom,
              dateTo: state.dateTo,
              rows: state.visibleRows,
            )
          : await exporter.employee(
              name: person.name,
              dateFrom: state.dateFrom,
              dateTo: state.dateTo,
              rows: state.scopedRows,
            );
      final saved = await widget.env.device.save(file);
      if (mounted && saved) context.showAppMessage('Файл сохранён');
    } catch (error) {
      if (mounted) context.showAppMessage(userErrorText(error));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _openSettings(WorkdaySettings initial) async {
    final saved = await showWorkdaySettingsSheet(
      context: context,
      initial: initial,
    );
    if (!mounted || saved == null) return;
    _bloc.add(AttendanceWorkdaySettingsSaved(saved));
  }

  Future<void> _pickEmployees(AttendanceState state) async {
    final keys = await showAttendanceEmployeePicker(
      context: context,
      employees: state.employees,
      selected: state.selectedKeys,
    );
    if (keys != null && mounted) _bloc.add(AttendanceEmployeesChanged(keys));
  }

  String _dayFooter(AttendanceState state, Map<AttendanceStatus, int> counts) {
    final total = counts.values.fold(0, (a, b) => a + b);
    if (total == 0) return 'Нет сотрудников в учёте за этот день';
    final present =
        (counts[AttendanceStatus.presentOnTime] ?? 0) +
        (counts[AttendanceStatus.late] ?? 0);
    final start = earliestArrival(state.scopedRows);
    final s = state.settings;
    return '$present из $total в офисе'
        '${start == null ? '' : ' · первый пришёл в ${formatAttendanceTime(start)}'}'
        ' · рабочий день ${s.startTime}–${s.endTime}';
  }

  String _periodFooter(List<EmployeePeriodSummary> people) {
    final n = people.length;
    final worked = people.fold(Duration.zero, (sum, p) => sum + p.worked);
    return '$n ${plural(n, 'сотрудник', 'сотрудника', 'сотрудников')}'
        ' · отработано ${formatWorkedLong(worked)}'
        ' · выходные без отметок не учитываются';
  }

  bool _canExplain(AttendanceRow row) {
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return false;
    final user = auth.user;
    return canAccessAdminPanel(user.role, user.position) ||
        row.appUserId == user.id;
  }

  void _openRow(AttendanceRow row) => showAttendanceRowSheet(
    context: context,
    rowKey: row.key,
    onUpload: _canExplain(row) ? () => _pickExplanation(row.key) : null,
  );

  void _showMessage(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    final canManageCameras =
        auth is AuthAuthenticated &&
        canManageCameraData(auth.user.role, auth.user.position);
    final canEditSettings =
        auth is AuthAuthenticated &&
        canAccessAdminPanel(auth.user.role, auth.user.position);

    return BlocConsumer<AttendanceBloc, AttendanceState>(
      listenWhen: (a, b) => a.messageId != b.messageId && b.message != null,
      listener: (context, state) => _showMessage(state.message!),
      builder: (context, state) {
        final now = _bloc.now();
        final visible = state.visibleRows;
        final counts = state.counts;
        final people = state.isPeriod
            ? summarizeByEmployee(visible, now)
            : const <EmployeePeriodSummary>[];
        final scopedPeople = state.isPeriod
            ? summarizeByEmployee(state.scopedRows, now)
            : const <EmployeePeriodSummary>[];

        return RefreshIndicator.adaptive(
          onRefresh: _refresh,
          child: ResponsivePageBody(
            edgeToEdge: true,
            child: Builder(
              builder: (context) => CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: PageInsets.list(context),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AttendanceToolbar(
                                dateFrom: state.dateFrom,
                                dateTo: state.dateTo,
                                today: state.today,
                                selectedEmployees: state.selectedKeys.length,
                                onPeriod: (from, to) => _bloc.add(
                                  AttendancePeriodChanged(from, to),
                                ),
                                onEmployees: state.employees.isEmpty
                                    ? null
                                    : () => _pickEmployees(state),
                                onSettings: canEditSettings
                                    ? () => _openSettings(state.settings)
                                    : null,
                              ),
                              if (!state.isPeriod) ...[
                                const SizedBox(height: 4),
                                AttendanceWeekStrip(
                                  anchor: state.anchor,
                                  selected: state.dateFrom,
                                  today: state.today,
                                  onDay: (day) =>
                                      _bloc.add(AttendanceDaySelected(day)),
                                  onShift: (delta) =>
                                      _bloc.add(AttendanceWeekShifted(delta)),
                                ),
                              ],
                              if (state.selectedKeys.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                AttendanceSelectedEmployees(
                                  employees: state.employees,
                                  selected: state.selectedKeys,
                                  onChanged: (keys) => _bloc.add(
                                    AttendanceEmployeesChanged(keys),
                                  ),
                                  onOpen: () => _pickEmployees(state),
                                ),
                              ],
                              const SizedBox(height: 10),
                              AttendanceStatsCard(
                                counts: counts,
                                selected: state.statusFilter,
                                isPeriod: state.isPeriod,
                                loading: state.loading && state.rows.isEmpty,
                                onSelect: (s) =>
                                    _bloc.add(AttendanceStatusFilterChanged(s)),
                                footer: state.isPeriod
                                    ? _periodFooter(scopedPeople)
                                    : _dayFooter(state, counts),
                              ),
                              const SizedBox(height: 8),
                              BlocProvider.value(
                                value: _cameras,
                                child: AttendanceCameraCard(
                                  dateFrom: state.dateFrom,
                                  dateTo:
                                      state.dateTo.compareTo(state.today) > 0
                                      ? state.today
                                      : state.dateTo,
                                  canManage: canManageCameras,
                                  device: widget.env.device,
                                  onChanged: () =>
                                      _bloc.add(const AttendanceRefreshed()),
                                ),
                              ),
                              if (state.rows.isNotEmpty)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed:
                                        _exporting ||
                                            state.loading ||
                                            visible.isEmpty
                                        ? null
                                        : () => _export(state),
                                    icon: _exporting
                                        ? const SizedBox.square(
                                            dimension: 18,
                                            child: AppSpinner(strokeWidth: 2),
                                          )
                                        : const AppIcon(
                                            Icons.table_view_outlined,
                                            size: 20,
                                          ),
                                    label: Text(
                                      state.singleEmployee
                                          ? 'Excel по сотруднику'
                                          : 'Выгрузить в Excel',
                                    ),
                                  ),
                                ),
                              if (state.isPeriod && !state.singleEmployee) ...[
                                const SizedBox(height: 10),
                                AppSegmentedControl<AttendanceView>(
                                  showSelectedIcon: false,
                                  style: const ButtonStyle(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  segments: const [
                                    ButtonSegment(
                                      value: AttendanceView.summary,
                                      label: Text('Сводка'),
                                    ),
                                    ButtonSegment(
                                      value: AttendanceView.days,
                                      label: Text('По дням'),
                                    ),
                                  ],
                                  selected: {state.view},
                                  onSelectionChanged: (v) =>
                                      _bloc.add(AttendanceViewChanged(v.first)),
                                ),
                              ],
                              const SizedBox(height: 6),
                              SizedBox(
                                height: 3,
                                child: state.loading && state.rows.isNotEmpty
                                    ? const LinearProgressIndicator()
                                    : null,
                              ),
                              const SizedBox(height: 4),
                            ],
                          ),
                        ),
                        ..._content(state, visible, people, now),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _content(
    AttendanceState state,
    List<AttendanceRow> visible,
    List<EmployeePeriodSummary> people,
    DateTime now,
  ) {
    if (state.load == AttendanceLoad.failure) {
      return [
        SliverToBoxAdapter(
          child: _Message(
            icon: Icons.cloud_off_rounded,
            title: 'Не удалось загрузить посещаемость',
            text: state.error,
            action: FilledButton.tonal(
              onPressed: () => _bloc.add(const AttendanceRefreshed()),
              child: const Text('Повторить'),
            ),
          ),
        ),
      ];
    }
    if ((state.loading || state.load == AttendanceLoad.initial) &&
        state.rows.isEmpty) {
      return [const _Skeleton()];
    }
    if (visible.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: _Message(
            icon: Icons.event_busy_rounded,
            title: state.statusFilter != null || state.selectedKeys.isNotEmpty
                ? 'Нет записей по фильтру'
                : 'Нет данных за выбранный период',
            action: state.statusFilter != null || state.selectedKeys.isNotEmpty
                ? TextButton(
                    onPressed: () {
                      _bloc
                        ..add(const AttendanceStatusFilterChanged(null))
                        ..add(const AttendanceEmployeesChanged({}));
                    },
                    child: const Text('Сбросить фильтры'),
                  )
                : null,
          ),
        ),
      ];
    }

    if (state.showSummary) {
      return [
        SliverList.separated(
          itemCount: people.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (_, i) => AttendanceSummaryTile(
            summary: people[i],
            onTap: () => _bloc.add(AttendanceEmployeeOpened(people[i].key)),
          ),
        ),
        const _Footer(''),
      ];
    }

    if (!state.isPeriod) {
      return [
        SliverList.separated(
          itemCount: visible.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (_, i) => AttendanceRowTile(
            row: visible[i],
            now: now,
            onTap: () => _openRow(visible[i]),
          ),
        ),
        const _Footer(''),
      ];
    }

    final entries = <Object>[];
    String? day;
    for (final row in visible) {
      if (row.date != day) {
        day = row.date;
        entries.add(day);
      }
      entries.add(row);
    }
    return [
      SliverList.builder(
        itemCount: entries.length,
        itemBuilder: (_, i) {
          final entry = entries[i];
          if (entry is String) {
            final ofDay = visible.where((r) => r.date == entry);
            return AttendanceDayHeader(
              day: entry,
              late: ofDay
                  .where((r) => statusOf(r) == AttendanceStatus.late)
                  .length,
              absent: ofDay
                  .where((r) => statusOf(r) == AttendanceStatus.absent)
                  .length,
            );
          }
          final row = entry as AttendanceRow;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: AttendanceRowTile(
              row: row,
              now: now,
              onTap: () => _openRow(row),
            ),
          );
        },
      ),
      const _Footer(''),
    ];
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    this.text,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Column(
        children: [
          AppIcon(icon, size: 44, color: scheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (text != null && text!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              text!,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(
      context,
    ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6);
    return SliverList.separated(
      itemCount: 6,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (_, _) => Container(
        height: 60,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      sliver: SliverToBoxAdapter(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
