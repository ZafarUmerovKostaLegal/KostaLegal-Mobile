import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/call_logic.dart';
import '../../domain/call_models.dart';
import '../../domain/call_repository.dart';
import '../bloc/call_files_cubit.dart';
import '../bloc/call_schedule_cubit.dart';
import '../call_device.dart';
import '../widgets/call_event_sheet.dart';
import '../widgets/call_files_sheet.dart';
import '../widgets/call_form.dart';
import '../widgets/call_month_grid.dart';

class CallSchedulePage extends StatefulWidget {
  const CallSchedulePage({
    super.key,
    required this.repository,
    required this.user,
    this.device = const PlatformCallDevice(),
  });

  final CallRepository repository;
  final User? user;
  final CallDevice device;

  @override
  State<CallSchedulePage> createState() => _CallSchedulePageState();
}

class _CallSchedulePageState extends State<CallSchedulePage> {
  CallScheduleCubit get _cubit => context.read();

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  Future<void> _create() async {
    final cubit = _cubit;
    final created = await showAppSheet<bool>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: CallForm(day: cubit.state.selected),
      ),
    );
    if (created == true && mounted) context.showAppMessage('Звонок создан');
  }

  void _openEvent(CallEvent event) => showAppSheet<void>(
    context: context,
    builder: (_) => CallEventSheet(event: event, device: widget.device),
  );

  void _openFiles(DateTime day) {
    final cubit = _cubit;
    showAppSheet<void>(
      context: context,
      builder: (_) => BlocProvider(
        create: (_) => CallFilesCubit(
          repository: widget.repository,
          day: day,
          onCount: (count) => cubit.setFileCount(day, count),
        ),
        child: CallFilesSheet(device: widget.device, user: widget.user),
      ),
    );
  }

  Future<void> _pickCalendar(CallScheduleState state) async {
    final picked = await showAppActionSheet<String>(
      context: context,
      title: 'Календарь',
      caption: state.mailbox?.address ?? '',
      icon: Icons.calendar_month_outlined,
      actions: [
        for (final row in calendarOptions(state.mailbox?.calendars ?? const []))
          AppSheetActionItem(
            value: row.id,
            icon: Icons.calendar_month_outlined,
            label: row.name,
            selected: row.id == state.calendarId,
          ),
      ],
    );
    if (picked != null && mounted) _cubit.selectCalendar(picked);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<CallScheduleCubit, CallScheduleState>(
        builder: (context, state) => Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: ResponsivePageBody(
            edgeToEdge: true,
            child: Builder(
              builder: (context) => Column(
                children: [
                  PageGutter(child: _toolbar(context, state)),
                  SizedBox(
                    height: 10,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: state.loading
                          ? const LinearProgressIndicator(minHeight: 2)
                          : null,
                    ),
                  ),
                  Expanded(
                    child: RefreshIndicator.adaptive(
                      onRefresh: _cubit.load,
                      child: _content(context, state),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _toolbar(BuildContext context, CallScheduleState state) {
    final scheme = Theme.of(context).colorScheme;
    final title = DateFormat('LLLL y', 'ru').format(state.month);
    return Row(
      children: [
        Expanded(
          child: Material(
            color: scheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: 44,
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Предыдущий месяц',
                    onPressed: () => _cubit.stepMonth(-1),
                    icon: const AppIcon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      title[0].toUpperCase() + title.substring(1),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Следующий месяц',
                    onPressed: () => _cubit.stepMonth(1),
                    icon: const AppIcon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (state.mailbox != null)
          AppToolButton(
            icon: Icons.calendar_month_outlined,
            tooltip: 'Выбрать календарь',
            onPressed: () => _pickCalendar(state),
          ),
        const SizedBox(width: 8),
        AppToolButton(
          icon: Icons.add_rounded,
          tooltip: 'Новый звонок',
          filled: true,
          onPressed: _create,
        ),
      ],
    );
  }

  Widget _content(BuildContext context, CallScheduleState state) {
    final byDay = callsByDay(state.events);
    final key = callYmd(state.selected);
    final calls = byDay[key] ?? const <CallEvent>[];
    final files = state.fileCounts[key] ?? 0;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: PageInsets.list(context),
      children: [
        if (state.error case final error?)
          AppErrorBanner(error, onRetry: _cubit.load),
        CallMonthGrid(
          month: state.month,
          today: state.today,
          selected: state.selected,
          byDay: byDay,
          fileCounts: state.fileCounts,
          onSelect: _cubit.select,
          onStep: _cubit.stepMonth,
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    callDateLong(state.selected),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  AppHint(
                    calls.isEmpty
                        ? 'Звонков нет'
                        : callCountLabel(calls.length),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (state.selected != state.today) ...[
              AppToolButton(
                icon: Icons.today_rounded,
                tooltip: 'Сегодня',
                onPressed: () => _cubit.select(state.today),
              ),
              const SizedBox(width: 8),
            ],
            AppToolButton(
              icon: Icons.attach_file_rounded,
              tooltip: 'Файлы дня',
              badge: files,
              onPressed: () => _openFiles(state.selected),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final event in calls)
          _CallTile(
            key: ValueKey(event.id),
            event: event,
            onTap: () => _openEvent(event),
          ),
      ],
    );
  }
}

class _CallTile extends StatelessWidget {
  const _CallTile({super.key, required this.event, required this.onTap});

  final CallEvent event;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final details = [
      if (!event.allDay && event.minutes > 0) callDuration(event.minutes),
      if (event.place.isNotEmpty) event.place,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                SizedBox(
                  width: 58,
                  child: Text(
                    callTime(event),
                    style: TextStyle(
                      fontSize: event.allDay ? 12.5 : 15,
                      fontWeight: FontWeight.w700,
                      color: scheme.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (details.isNotEmpty)
                        Text(
                          details,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                AppIcon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
