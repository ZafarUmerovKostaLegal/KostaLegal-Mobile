import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/todo_logic.dart';
import '../../domain/todo_models.dart';
import '../bloc/todo_cubit.dart';
import '../todo_ui.dart';

Future<void> showTodoPlanner(BuildContext context) =>
    showTodoSheet<void>(context, const TodoPlannerSheet(), expand: true);

class TodoPlannerSheet extends StatefulWidget {
  const TodoPlannerSheet({super.key});

  @override
  State<TodoPlannerSheet> createState() => _TodoPlannerSheetState();
}

class _TodoPlannerSheetState extends State<TodoPlannerSheet> {
  static const _hourHeight = 44.0;

  late final TodoCubit _cubit = context.todo;
  late DateTime _now = _cubit.now();
  late DateTime _day = DateTime(_now.year, _now.month, _now.day);
  late final Timer _timer;
  late final _hours = ScrollController(
    initialScrollOffset: ((_now.hour - 1) * _hourHeight).clamp(0, 18 * 44),
  );
  int? _hour;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _now = _cubit.now()),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    _hours.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final url = await _cubit.calendarConnectUrl();
    if (url == null) return;
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
    if (!opened && mounted) {
      context.todoMessage('Не удалось подключить календарь');
    }
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<TodoCubit, TodoState>(
    builder: (context, state) {
      final month = state.plannerMonth ?? _day;
      final events = [
        for (final e in state.events)
          if (todoEventOnDay(e, _day)) e,
      ];
      final connected = state.calendarConnected;
      return AppSheetLayout(
        header: AppSheetHeader(
          icon: Icons.calendar_month_outlined,
          caption: sameTodoDay(_day, _now) ? 'Сегодня' : 'Выбрано',
          title: '${todoWeekdays[_day.weekday - 1]}, ${todoShortDate(_day)}',
          trailing: Text(
            '${todoTime(_now)}:${'${_now.second}'.padLeft(2, '0')}',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: context.todoScheme.primary,
            ),
          ),
          onClose: () => Navigator.of(context).pop(),
        ),
        scrollable: false,
        bodyPadding: EdgeInsets.zero,
        body: LayoutBuilder(
          builder: (context, box) {
            final calendar = Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: _Month(
                month: month,
                today: _now,
                selected: _day,
                events: state.events,
                onSelect: (d) => setState(() => _day = d),
                onShift: (delta) =>
                    _cubit.showMonth(DateTime(month.year, month.month + delta)),
              ),
            );
            final schedule = connected
                ? _schedule(events)
                : _Connect(
                    loading: state.calendarLoading,
                    error: state.calendarError,
                    onConnect: _connect,
                    onRetry: _cubit.loadCalendar,
                  );
            final progress = SizedBox(
              height: 3,
              child: state.calendarLoading
                  ? const LinearProgressIndicator()
                  : null,
            );
            if (box.maxHeight < 520) {
              return ListView(
                children: [
                  progress,
                  calendar,
                  SizedBox(height: 280, child: schedule),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                progress,
                calendar,
                if (connected && state.calendarError != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TodoHint(state.calendarError!, error: true),
                  ),
                Expanded(child: schedule),
              ],
            );
          },
        ),
        footer: connected
            ? AppSheetFooterButtons(
                primaryLabel: 'Добавить событие',
                secondaryLabel: 'Закрыть',
                primaryFlex: 2,
                onPrimary: () => showTodoSheet<void>(
                  context,
                  TodoEventForm(day: _day, hour: _hour),
                ),
              )
            : null,
      );
    },
  );

  Widget _schedule(List<TodoCalendarEvent> events) {
    final scheme = context.todoScheme;
    final today = sameTodoDay(_day, _now);
    return ListView.builder(
      controller: _hours,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: 24,
      itemBuilder: (context, h) {
        final current = today && h == _now.hour;
        final selected = _hour == h;
        final inHour = [
          for (final e in events)
            if (todoEventInHour(e, _day, h)) e,
        ];
        return Semantics(
          button: true,
          selected: selected,
          child: InkWell(
            onTap: () => setState(() => _hour = selected ? null : h),
            borderRadius: BorderRadius.circular(8),
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: selected
                    ? scheme.primary.withValues(alpha: 0.12)
                    : current
                    ? scheme.primary.withValues(alpha: 0.05)
                    : null,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _hourHeight),
                child: Row(
                  children: [
                    SizedBox(
                      width: 54,
                      child: Text(
                        '${'$h'.padLeft(2, '0')}:00',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: current
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: current
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(
                      child: inHour.isEmpty
                          ? Divider(
                              height: 1,
                              color: scheme.outlineVariant.withValues(
                                alpha: 0.6,
                              ),
                            )
                          : Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final e in inHour) _EventChip(event: e),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EventChip extends StatelessWidget {
  const _EventChip({required this.event});

  final TodoCalendarEvent event;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: todoOutlook.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: const Border(left: BorderSide(color: todoOutlook, width: 3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              event.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TodoHint(todoEventTime(event)),
        ],
      ),
    );
  }
}

class _Connect extends StatelessWidget {
  const _Connect({
    required this.loading,
    required this.error,
    required this.onConnect,
    required this.onRetry,
  });

  final bool loading;
  final String? error;
  final VoidCallback onConnect;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: TodoHint('Загрузка…'));
    }
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppSheetIconTile(
              icon: Icons.calendar_month_outlined,
              size: 48,
              color: todoOutlook,
            ),
            const SizedBox(height: 10),
            Text(
              'Outlook календарь',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: context.todoScheme.onSurface,
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
                child: TodoHint(error!, error: true, center: true),
              ),
            const SizedBox(height: 12),
            FilledButton(onPressed: onConnect, child: const Text('Подключить')),
            if (error != null)
              TextButton(onPressed: onRetry, child: const Text('Повторить')),
          ],
        ),
      ),
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({
    required this.month,
    required this.today,
    required this.selected,
    required this.events,
    required this.onSelect,
    required this.onShift,
  });

  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final List<TodoCalendarEvent> events;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final days = todoMonthGrid(month);
    final busy = {
      for (final e in events)
        DateTime(e.start.year, e.start.month, e.start.day),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Предыдущий месяц',
              onPressed: () => onShift(-1),
              icon: const AppIcon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Text(
                '${todoMonths[month.month - 1]} ${month.year}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Следующий месяц',
              onPressed: () => onShift(1),
              icon: const AppIcon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        Row(
          children: [
            for (final d in todoWeekdays)
              Expanded(child: TodoHint(d, center: true)),
          ],
        ),
        const SizedBox(height: 2),
        for (var week = 0; week < 6; week++)
          Row(
            children: [
              for (final d in days.skip(week * 7).take(7))
                Expanded(
                  child: _Day(
                    day: d,
                    muted: d.month != month.month,
                    today: sameTodoDay(d, today),
                    selected: sameTodoDay(d, selected),
                    busy: busy.contains(d),
                    onTap: () => onSelect(d),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.muted,
    required this.today,
    required this.selected,
    required this.busy,
    required this.onTap,
  });

  final DateTime day;
  final bool muted;
  final bool today;
  final bool selected;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.todoScheme;
    final color = selected
        ? scheme.onPrimary
        : today
        ? scheme.primary
        : muted
        ? scheme.onSurfaceVariant.withValues(alpha: 0.45)
        : day.weekday > 5
        ? scheme.error
        : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: InkResponse(
        key: ValueKey('planner-${day.year}-${day.month}-${day.day}'),
        onTap: onTap,
        radius: 20,
        child: Center(
          child: Container(
            width: 34,
            height: 34,
            margin: const EdgeInsets.symmetric(vertical: 1),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? scheme.primary : null,
              border: today && !selected
                  ? Border.all(color: scheme.primary, width: 1.4)
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '${day.day}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
                if (busy)
                  Positioned(
                    bottom: 3,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? scheme.onPrimary : todoOutlook,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TodoEventForm extends StatefulWidget {
  const TodoEventForm({super.key, required this.day, this.hour});

  final DateTime day;
  final int? hour;

  @override
  State<TodoEventForm> createState() => _TodoEventFormState();
}

class _TodoEventFormState extends State<TodoEventForm> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  late DateTime _day = widget.day;
  late TimeOfDay _start = TimeOfDay(hour: widget.hour ?? 9, minute: 0);
  late TimeOfDay _end = _start.hour == 23
      ? const TimeOfDay(hour: 23, minute: 59)
      : TimeOfDay(hour: _start.hour + 1, minute: 0);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  DateTime _at(TimeOfDay t) =>
      DateTime(_day.year, _day.month, _day.day, t.hour, t.minute);

  Future<void> _pickDay() async {
    final day = await showAppDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2000),
      lastDate: DateTime(_day.year + 20),
    );
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _pickTime({required bool start}) async {
    final time = await showAppTimePicker(
      context: context,
      initialTime: start ? _start : _end,
    );
    if (time == null || !mounted) return;
    setState(() {
      if (start) {
        _start = time;
      } else {
        _end = time;
      }
    });
  }

  Future<void> _submit() async {
    if (!_at(_end).isAfter(_at(_start))) {
      setState(() => _error = 'Окончание должно быть позже начала');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.todo.createEvent(
      TodoEventDraft(
        subject: _title.text.trim(),
        start: _at(_start),
        end: _at(_end),
        body: _body.text.trim(),
      ),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.event_outlined,
      caption: 'Outlook календарь',
      title: 'Новое событие',
      onClose: () => Navigator.of(context).pop(),
    ),
    bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _title,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: todoField(context, 'Встреча, звонок...'),
        ),
        const SizedBox(height: 8),
        AppSheetAction(
          icon: Icons.calendar_today_outlined,
          label: 'Дата',
          hint: '${todoShortDate(_day)} ${_day.year}',
          onTap: _pickDay,
        ),
        Row(
          children: [
            Expanded(
              child: AppSheetAction(
                icon: Icons.schedule_rounded,
                label: 'Начало',
                hint: todoTime(_at(_start)),
                onTap: () => _pickTime(start: true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppSheetAction(
                icon: Icons.schedule_rounded,
                label: 'Конец',
                hint: todoTime(_at(_end)),
                onTap: () => _pickTime(start: false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _body,
          minLines: 3,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: todoField(context, 'Описание события...'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          TodoHint(_error!, error: true),
        ],
      ],
    ),
    footer: AppSheetFooterButtons(
      primaryLabel: 'Создать событие',
      primaryFlex: 2,
      busy: _busy,
      onPrimary: _title.text.trim().isEmpty ? null : _submit,
    ),
  );
}
