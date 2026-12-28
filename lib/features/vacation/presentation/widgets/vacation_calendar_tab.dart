import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/utils/vacation_attendance.dart';
import '../../domain/utils/vacation_logic.dart';
import '../bloc/vacation_cubit.dart';
import '../vacation_ui.dart';
import 'leave_request_form.dart';
import 'vacation_month_picker.dart';

class VacationCalendarTab extends StatefulWidget {
  const VacationCalendarTab({super.key, required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  State<VacationCalendarTab> createState() => _VacationCalendarTabState();
}

class _VacationCalendarTabState extends State<VacationCalendarTab> {
  late int _month;

  @override
  void initState() {
    super.initState();
    final s = context.read<VacationCubit>().state;
    final today = vacationParseYmd(s.today);
    _month = today.year == s.year ? today.month : 1;
    context.read<VacationCubit>().showLates();
  }

  void _setMonth(int month) {
    final cubit = context.read<VacationCubit>();
    if (month < 1) {
      cubit.changeYear(cubit.state.year - 1);
      month = 12;
    } else if (month > 12) {
      cubit.changeYear(cubit.state.year + 1);
      month = 1;
    }
    setState(() => _month = month);
  }

  Future<void> _pickMonth() async {
    final cubit = context.read<VacationCubit>();
    final picked = await showVacationMonthPicker(
      context,
      year: cubit.state.year,
      month: _month,
      counts: peopleByMonth(cubit.state.absences, cubit.state.year),
    );
    if (picked == null || !mounted) return;
    final (year, month) = picked;
    if (year != cubit.state.year) cubit.changeYear(year);
    setState(() => _month = month);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<VacationCubit>().state;
    final year = state.year;
    final byDate = state.absenceIndex;
    final runs = absenceRunsInMonth(state.absences, year, _month);
    final keys = {
      for (final a in state.absences) absenceKeyOf(a.kind, a.kindCode),
    }.toList()..sort((a, b) => a.index.compareTo(b.index));

    return Column(
      children: [
        PageGutter(
          child: Row(
            children: [
              Expanded(
                child: _MonthBar(
                  label: '${ruMonths[_month - 1]} $year',
                  onStep: (d) => _setMonth(_month + d),
                  onPick: _pickMonth,
                ),
              ),
              const SizedBox(width: 8),
              AppToolButton(
                icon: Icons.add_rounded,
                tooltip: 'Новая заявка',
                filled: true,
                onPressed: () => showLeaveRequestForm(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: _content(context, state, byDate, runs, keys)),
      ],
    );
  }

  Widget _content(
    BuildContext context,
    VacationState state,
    Map<String, List<AbsenceDay>> byDate,
    List<PersonAbsenceRun> runs,
    List<AbsenceKey> keys,
  ) {
    final year = state.year;
    final lates = latesInMonth(state.shownLates, year, _month);
    final lateTotal = lates.fold(0, (sum, marks) => sum + marks.length);
    return RefreshIndicator.adaptive(
      onRefresh: widget.onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          bottom: 24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: withPageGutter([
          if (state.absenceError != null)
            VacationMessage(
              icon: Icons.cloud_off_rounded,
              title: 'График не загрузился',
              text: state.absenceError,
              action: FilledButton(
                style: appButtonStyle,
                onPressed: widget.onRefresh,
                child: const Text('Повторить'),
              ),
            )
          else ...[
            _MonthGrid(
              year: year,
              month: _month,
              today: state.today,
              byDate: byDate,
              lateDays: {for (final mark in state.shownLates) mark.date},
              onStep: (d) => _setMonth(_month + d),
              onDay: (ymd) => showAbsenceDaySheet(context, ymd),
            ),
            if (keys.isNotEmpty || state.shownLates.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  for (final k in keys)
                    _LegendItem(
                      color: absenceColor(k),
                      label: absenceKeyLabel(k),
                    ),
                  if (state.shownLates.isNotEmpty)
                    const _LegendItem(
                      color: vacationLateColor,
                      label: 'Опоздание',
                      ring: true,
                    ),
                ],
              ),
            ],
            if (state.lates.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: context.read<VacationCubit>().toggleLates,
                  icon: AppIcon(
                    state.latesHidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                  ),
                  label: Text(
                    state.latesHidden
                        ? 'Показать опоздания'
                        : 'Скрыть опоздания',
                  ),
                ),
              ),
            if (state.latesError != null) ...[
              const SizedBox(height: 10),
              AppErrorBanner(
                'Опоздания не загрузились. ${state.latesError}',
                onRetry: widget.onRefresh,
              ),
            ],
            VacationSectionTitle(
              runs.isEmpty
                  ? 'В ${ruMonthsPrepositional[_month - 1]} все на месте'
                  : 'Отсутствия в ${ruMonthsPrepositional[_month - 1]} · '
                        '${runs.map((r) => r.employeeId).toSet().length} '
                        '${vacationPlural(runs.map((r) => r.employeeId).toSet().length, 'человек', 'человека', 'человек')}',
            ),
            if (runs.isEmpty)
              const VacationMessage(
                icon: Icons.event_available_outlined,
                title: 'По графику отсутствий нет',
              )
            else
              for (final run in runs) ...[
                _RunTile(
                  run: run,
                  year: year,
                  onTap: () => showAbsenceDaySheet(
                    context,
                    run.from.compareTo(vacationYmd(DateTime(year, _month))) < 0
                        ? vacationYmd(DateTime(year, _month))
                        : run.from,
                  ),
                ),
                const SizedBox(height: 6),
              ],
            if (lates.isNotEmpty) ...[
              VacationSectionTitle(
                'Опоздания в ${ruMonthsPrepositional[_month - 1]} · $lateTotal',
              ),
              for (final marks in lates) ...[
                _LateTile(
                  marks: marks,
                  onTap: () => showAbsenceDaySheet(context, marks.last.date),
                ),
                const SizedBox(height: 6),
              ],
            ],
          ],
        ]),
      ),
    );
  }
}

const ruMonthsPrepositional = [
  'январе',
  'феврале',
  'марте',
  'апреле',
  'мае',
  'июне',
  'июле',
  'августе',
  'сентябре',
  'октябре',
  'ноябре',
  'декабре',
];

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.label,
    required this.onStep,
    required this.onPick,
  });

  final String label;
  final ValueChanged<int> onStep;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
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
              onPressed: () => onStep(-1),
              icon: const AppIcon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: InkWell(
                onTap: onPick,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    AppIcon(
                      Icons.expand_more_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Следующий месяц',
              onPressed: () => onStep(1),
              icon: const AppIcon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.year,
    required this.month,
    required this.today,
    required this.byDate,
    required this.lateDays,
    required this.onStep,
    required this.onDay,
  });

  final int year;
  final int month;
  final String today;
  final Map<String, List<AbsenceDay>> byDate;
  final Set<String> lateDays;
  final ValueChanged<int> onStep;
  final ValueChanged<String> onDay;

  static const _weekdays = ['пн', 'вт', 'ср', 'чт', 'пт', 'сб', 'вс'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final first = DateTime(year, month);
    final pad = first.weekday - 1;
    final days = DateTime(year, month + 1, 0).day;
    final cells = <int?>[
      for (var i = 0; i < pad; i++) null,
      for (var d = 1; d <= days; d++) d,
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return VacationCard(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v.abs() < 200) return;
          onStep(v < 0 ? 1 : -1);
        },
        child: Column(
          children: [
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        _weekdays[i],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: i >= 5
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            for (var row = 0; row < cells.length ~/ 7; row++)
              Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(child: _cell(context, cells[row * 7 + col])),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, int? day) {
    if (day == null) return const SizedBox(height: 50);
    final scheme = Theme.of(context).colorScheme;
    final date = DateTime(year, month, day);
    final ymd = vacationYmd(date);
    final marks = byDate[ymd] ?? const <AbsenceDay>[];
    final colors = <Color>{
      for (final m in marks) absenceColor(absenceKeyOf(m.kind, m.kindCode)),
    }.take(3).toList();
    final isToday = ymd == today;
    final weekend = isWeekendDate(date);

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: marks.isEmpty
            ? Colors.transparent
            : colors.first.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onDay(ymd),
          child: Container(
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: isToday
                  ? Border.all(color: scheme.primary, width: 1.6)
                  : null,
            ),
            child: Stack(
              children: [
                Align(
                  alignment: const Alignment(0, -0.35),
                  child: Text(
                    '$day',
                    style: TextStyle(
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                      color: isToday
                          ? scheme.primary
                          : weekend
                          ? scheme.error.withValues(alpha: 0.8)
                          : scheme.onSurface,
                    ),
                  ),
                ),
                Align(
                  alignment: const Alignment(0, 0.72),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final c in colors)
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                          ),
                        ),
                      if (lateDays.contains(ymd))
                        Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: context.readableInk(vacationLateColor),
                              width: 1.6,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (marks.length > 1)
                  Positioned(
                    top: 2,
                    right: 3,
                    child: Text(
                      '${marks.length}',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurfaceVariant,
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

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.ring = false,
  });

  final Color color;
  final String label;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: ring ? null : color,
            border: ring
                ? Border.all(color: context.readableInk(color), width: 1.6)
                : null,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _LateTile extends StatelessWidget {
  const _LateTile({required this.marks, required this.onTap});

  final List<LateMark> marks;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => VacationCard(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: Row(
      children: [
        VacationAvatar(name: marks.first.name, color: vacationLateColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                marks.first.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 1),
              AppHint(lateGroupText(marks)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        AppIcon(
          Icons.schedule_rounded,
          size: 20,
          color: context.readableInk(vacationLateColor),
        ),
      ],
    ),
  );
}

class _RunTile extends StatelessWidget {
  const _RunTile({required this.run, required this.year, this.onTap});

  final PersonAbsenceRun run;
  final int year;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final key = absenceKeyOf(run.kind, run.kindCode);
    final color = absenceColor(key);
    final scheme = Theme.of(context).colorScheme;
    return VacationCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          VacationAvatar(name: run.name, color: color, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  run.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 1),
                Text(
                  '${formatVacationRange(run.from, run.to, currentYear: year)}'
                  ' · ${daysWord(run.days)}',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: vacationSoft(context, color),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              _short(key),
              style: TextStyle(
                color: context.readableInk(color),
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _short(AbsenceKey key) => switch (key) {
    AbsenceKey.annual => 'Отпуск',
    AbsenceKey.sick => 'Больничный',
    AbsenceKey.dayOff => 'За свой счёт',
    AbsenceKey.business => 'Командировка',
    AbsenceKey.remote => 'Удалённо',
    AbsenceKey.redPass => 'Пропуск',
    AbsenceKey.other => 'Отсутствие',
  };
}

Future<void> showAbsenceDaySheet(BuildContext context, String ymd) {
  final cubit = context.read<VacationCubit>();
  return showAppSheet<void>(
    context: context,
    builder: (sheetContext) {
      final state = cubit.state;
      final byDate = state.absenceIndex;
      final people = byDate[ymd] ?? const <AbsenceDay>[];
      final lates = [
        for (final mark in state.shownLates)
          if (mark.date == ymd) mark,
      ];
      final date = vacationParseYmd(ymd);
      final canPlan = ymd.compareTo(state.today) >= 0;
      return AppSheetLayout(
        header: AppSheetHeader(
          icon: Icons.event_outlined,
          caption: ruWeekdays[date.weekday - 1],
          title: formatVacationDate(ymd),
          subtitle: people.isEmpty
              ? 'Все на месте'
              : 'Нет на месте: ${people.length} '
                    '${vacationPlural(people.length, 'человек', 'человека', 'человек')}',
        ),
        bodyPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (people.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    AppIcon(
                      Icons.event_available_outlined,
                      color: toneColor(LeaveTone.positive),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(child: Text('В этот день все на месте')),
                  ],
                ),
              )
            else ...[
              for (final p in people)
                Builder(
                  builder: (_) {
                    final key = absenceKeyOf(p.kind, p.kindCode);
                    final run = absenceRunAround(byDate, p);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: VacationAvatar(
                        name: p.name,
                        color: absenceColor(key),
                      ),
                      title: Text(p.name),
                      subtitle: Text(
                        '${absenceKeyLabel(key)} · '
                        '${formatVacationRange(run.from, run.to, currentYear: state.year)}',
                      ),
                    );
                  },
                ),
            ],
            if (lates.isNotEmpty) ...[
              VacationSectionTitle('Опоздания · ${lates.length}'),
              for (final mark in lates)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: VacationAvatar(
                    name: mark.name,
                    color: vacationLateColor,
                  ),
                  title: Text(mark.name),
                  subtitle: Text(
                    mark.arrival == null
                        ? 'Опоздание'
                        : 'Опоздание · приход ${mark.arrival}',
                  ),
                ),
            ],
          ],
        ),
        footer: canPlan
            ? AppSheetFooterButtons(
                secondaryLabel: 'Закрыть',
                primaryLabel: 'Оформить с этого дня',
                primaryFlex: 2,
                onPrimary: () {
                  Navigator.of(sheetContext).pop();
                  showLeaveRequestForm(
                    context,
                    initialRange: DateTimeRange(start: date, end: date),
                  );
                },
              )
            : const AppSheetCancelButton(label: 'Закрыть'),
      );
    },
  );
}
