import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/outlook_calendar_event.dart';
import '../../domain/entities/time_entry.dart';
import '../../domain/timesheet_dates.dart';
import '../../domain/timesheet_description.dart';
import '../../domain/tt_access.dart';
import '../bloc/timesheet_bloc.dart';
import '../bloc/timesheet_event.dart';
import '../bloc/timesheet_state.dart';
import '../tt_global_timer_controller.dart';
import '../outlook_time_request.dart';
import '../tt_outlook_calendar_controller.dart';
import '../widgets/timesheet_content.dart';
import '../widgets/timesheet_entry_editor_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/create_on_open.dart';

class TimesheetPage extends StatefulWidget {
  const TimesheetPage({
    super.key,
    this.embedded = false,
    this.createOnOpen = false,
    this.outlook,
    this.timeRequest,
  });

  final bool createOnOpen;

  final bool embedded;

  final TtOutlookCalendarController? outlook;
  final OutlookTimeRequest? timeRequest;

  @override
  State<TimesheetPage> createState() => _TimesheetPageState();
}

class _TimesheetPageState extends State<TimesheetPage>
    with WidgetsBindingObserver, CreateOnOpen {
  @override
  bool get createOnOpen => widget.createOnOpen;

  final _searchController = TextEditingController();
  TtOutlookCalendarController? get _outlook => widget.outlook;
  bool _billableOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.timeRequest?.addListener(_onTimeRequest);
    _start(context.read<AuthBloc>().state);
  }

  void _onTimeRequest() => setState(() {});

  void _openRequested(TimesheetReady state) {
    final request = widget.timeRequest;
    if (request == null || !request.hasPending) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final event = request.take();
      if (event == null) return;
      final start = OutlookCalendarHelpers.parseDateTime(
        event.startDateTime,
        event.startTimeZone,
      );
      unawaited(
        _openFromOutlook(context, state, event, start ?? DateTime.now()),
      );
    });
  }

  void _start(AuthState auth) {
    if (auth is AuthAuthenticated) {
      context.read<TimesheetBloc>().add(
        TimesheetStarted(
          auth.user.id,
          canOverrideLock: canOverrideWeeklyLock(auth.user),
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.timeRequest?.removeListener(_onTimeRequest);
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final ts = context.read<TimesheetBloc>().state;
    if (ts is! TimesheetReady) return;
    if (ts.viewMode == TimesheetViewMode.calendar ||
        ts.viewMode == TimesheetViewMode.day) {
      final outlook = _outlook;
      if (outlook != null) unawaited(outlook.refreshAfterResume(ts.anchorDate));
    }
  }

  Future<void> _refresh() async {
    final bloc = context.read<TimesheetBloc>();
    final completed = Completer<void>();
    final ts = bloc.state;
    final tasks = <Future<void>>[
      () async {
        bloc.add(TimesheetRefreshed(onComplete: completed.complete));
        try {
          await completed.future.timeout(const Duration(seconds: 45));
        } on TimeoutException catch (_) {}
      }(),
    ];
    final outlook = _outlook;
    if (outlook != null &&
        ts is TimesheetReady &&
        (ts.viewMode == TimesheetViewMode.calendar ||
            ts.viewMode == TimesheetViewMode.day)) {
      tasks.add(outlook.refreshForMonth(ts.anchorDate));
    }
    await Future.wait(tasks);
  }

  Future<void> _pickDate(TimesheetReady state) async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: state.anchorDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    context.read<TimesheetBloc>().add(TimesheetDateSelected(picked));
  }

  Future<void> _onStartFromEntry(
    BuildContext context,
    TimesheetReady state,
    TimeEntry entry,
  ) async {
    final today = TimesheetDates.ymd(DateTime.now());
    if (entry.workDate == today) {
      final notes = TimesheetDescription.parse(entry.description).notes;
      if (!TimesheetDescription.notesAreValid(notes)) {
        await _openEditor(context, state, cloneFrom: entry);
        return;
      }
      context.read<TimesheetBloc>().add(
        TimesheetTimerStarted(
          description: entry.description,
          isBillable: entry.isBillable,
          projectId: entry.projectId,
          projectName: entry.projectName,
          taskId: entry.taskId,
          workDate: entry.workDate,
        ),
      );
      return;
    }
    final copy = await showAppConfirmSheet(
      context: context,
      icon: Icons.content_copy_rounded,
      caption: 'Учёт времени',
      title: 'Добавить на сегодня?',
      message:
          'Запись за ${entry.workDate}. Создать копию на сегодня и заполнить время?',
      confirmLabel: 'На сегодня',
    );
    if (copy && context.mounted) {
      await _openEditor(context, state, cloneFrom: entry);
    }
  }

  Future<void> _openFromOutlook(
    BuildContext context,
    TimesheetReady state,
    OutlookCalendarEvent event,
    DateTime day,
  ) async {
    final ymd = TimesheetDates.ymd(day);
    final today = TimesheetDates.ymd(DateTime.now());
    if (ymd.compareTo(today) > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Нельзя добавить время на будущую дату')),
      );
      return;
    }
    if (state.editsBlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Период закрыт для редактирования')),
      );
      return;
    }
    final hours = OutlookCalendarHelpers.durationHoursOnDay(event, day);
    final notes = OutlookCalendarHelpers.notesDefault(event);
    final seed = TimeEntry(
      id: 'outlook_${event.id}',
      authUserId: state.authUserId,
      workDate: ymd,
      durationSeconds: 0,
      isBillable: true,
      description: '\n$notes',
    );
    await _openEditor(
      context,
      state,
      cloneFrom: seed,
      preferredTaskName: OutlookCalendarHelpers.telephoneCallsTaskName,
      seedDurationSeconds: (hours * 3600).round(),
      forceWorkDate: ymd,
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    TimesheetReady state, {
    TimeEntry? entry,
    TimeEntry? cloneFrom,
    String? preferredTaskName,
    int? seedDurationSeconds,
    String? forceWorkDate,
  }) async {
    if (state.editsBlocked && entry == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Период закрыт для редактирования')),
      );
      return;
    }
    final bloc = context.read<TimesheetBloc>();
    final globalTimer = context.read<TtGlobalTimerController>();
    final timerRunning = globalTimer.isActive || state.runningTimer != null;
    if (entry == null && timerRunning) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Остановите таймер, чтобы добавить время'),
        ),
      );
      return;
    }
    final today = TimesheetDates.ymd(DateTime.now());
    final draft = await showTimesheetEntryEditor(
      context: context,
      projects: state.projects,
      initial: entry,
      cloneFrom: cloneFrom,
      preferredTaskName: preferredTaskName,
      seedDurationSeconds: seedDurationSeconds,
      defaultWorkDate:
          forceWorkDate ?? (cloneFrom != null ? today : state.activeDayYmd),
      loadTasks: bloc.listTasks,
      timerAlreadyRunning: timerRunning,
    );
    if (draft == null || !context.mounted) return;
    final current = bloc.state;
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated ||
        auth.user.id != state.authUserId ||
        current is! TimesheetReady ||
        current.authUserId != state.authUserId) {
      return;
    }
    final description =
        TimesheetDescription.build(draft.taskName, draft.notes) ?? '';
    if (draft.startTimer) {
      bloc.add(
        TimesheetTimerStarted(
          description: description.isEmpty ? null : description,
          isBillable: draft.isBillable,
          projectId: draft.projectId,
          projectName: draft.projectName,
          taskId: draft.taskId,
          workDate: draft.workDate,
        ),
      );
      return;
    }
    if (draft.isEdit) {
      bloc.add(
        TimesheetEntryUpdated(
          entryId: draft.entryId!,
          durationSeconds: draft.durationSeconds,
          description: description,
          isBillable: draft.isBillable,
          workDate: draft.workDate,
          projectId: draft.projectId,
          taskId: draft.taskId,
        ),
      );
    } else {
      bloc.add(
        TimesheetEntryAdded(
          durationSeconds: draft.durationSeconds,
          description: description,
          isBillable: draft.isBillable,
          workDate: draft.workDate,
          projectId: draft.projectId,
          taskId: draft.taskId,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (_, state) => _start(state),
      child: BlocConsumer<TimesheetBloc, TimesheetState>(
        listenWhen: (previous, next) =>
            next is TimesheetReady &&
            (previous is! TimesheetReady ||
                previous.actionError != next.actionError ||
                previous.actionMessage != next.actionMessage),
        listener: (context, state) {
          if (state is TimesheetReady) {
            final msg = state.actionError ?? state.actionMessage;
            if (msg != null) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(msg),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
            }
          }
        },
        builder: (context, state) {
          if (state is TimesheetLoading || state is TimesheetInitial) {
            return const Center(child: AppSpinner());
          }
          if (state is TimesheetFailure) {
            return _ErrorBody(
              message: state.message,
              onRetry: () => _start(context.read<AuthBloc>().state),
            );
          }
          if (state is! TimesheetReady) {
            return const SizedBox.shrink();
          }
          final auth = context.watch<AuthBloc>().state;
          if (auth is! AuthAuthenticated || auth.user.id != state.authUserId) {
            return const Center(child: AppSpinner());
          }
          final bloc = context.read<TimesheetBloc>();
          if (state.viewMode == TimesheetViewMode.calendar ||
              state.viewMode == TimesheetViewMode.day) {
            final outlook = _outlook;
            if (outlook != null) {
              unawaited(outlook.ensureLoaded(state.anchorDate));
            }
          }
          openCreateOnce(() => _openEditor(this.context, state));
          _openRequested(state);
          return TimesheetContent(
            state: state,
            embedded: widget.embedded,
            searchController: _searchController,
            billableOnly: _billableOnly,
            onBillableOnlyChanged: (v) => setState(() => _billableOnly = v),
            onSelectDate: (date) => bloc.add(
              TimesheetDateSelected(
                date,
                viewMode: state.viewMode == TimesheetViewMode.week
                    ? TimesheetViewMode.day
                    : null,
              ),
            ),
            onSelectCalendarDay: (date) =>
                bloc.add(TimesheetDateSelected(date)),
            onShift: (delta) => bloc.add(TimesheetDateShifted(delta)),
            onPickDate: () => _pickDate(state),
            onViewChanged: (mode) => bloc.add(TimesheetViewModeChanged(mode)),
            onRefresh: _refresh,
            onAdd: () => _openEditor(context, state),
            onEdit: (entry) => _openEditor(context, state, entry: entry),
            onDelete: (entry) => bloc.add(TimesheetEntryDeleted(entry.id)),
            onStartTimer: (entry) => _onStartFromEntry(context, state, entry),
            onUnlocked: () =>
                bloc.add(TimesheetDayUnlocked(state.activeDayYmd)),
            outlook: _outlook,
            onAddFromOutlook: (event, day) =>
                _openFromOutlook(context, state, event, day),
          );
        },
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Повторить')),
          ],
        ),
      ),
    );
  }
}
