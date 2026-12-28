import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/utils/vacation_analytics.dart';
import '../../domain/utils/vacation_dates.dart';
import '../../domain/utils/vacation_logic.dart';
import '../../domain/utils/vacation_staff.dart';
import '../bloc/vacation_analytics_cubit.dart';
import '../bloc/vacation_cubit.dart';
import '../vacation_env.dart';
import '../vacation_ui.dart';
import '../widgets/year_stepper.dart';

Future<void> openVacationAnalytics(BuildContext context) {
  final env = context.read<VacationEnv>();
  final state = context.read<VacationCubit>().state;
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute(
      builder: (_) => BlocProvider(
        create: (_) => VacationAnalyticsCubit(
          repository: env.repository,
          schedule: env.schedule,
          year: state.year,
          today: state.today,
        )..load(),
        child: const VacationAnalyticsPage(),
      ),
    ),
  );
}

const _conflictsShown = 8;

class VacationAnalyticsPage extends StatefulWidget {
  const VacationAnalyticsPage({super.key});

  @override
  State<VacationAnalyticsPage> createState() => _VacationAnalyticsPageState();
}

class _VacationAnalyticsPageState extends State<VacationAnalyticsPage> {
  final _search = TextEditingController();
  String _query = '';
  bool _allConflicts = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Анализ отпусков')),
    body: BlocBuilder<VacationAnalyticsCubit, VacationAnalyticsState>(
      builder: (context, state) {
        final cubit = context.read<VacationAnalyticsCubit>();
        final report = state.report;
        final rows = [
          for (final row in report?.employees ?? const <EmployeeVacation>[])
            if (matchesStaffQuery(_query, [row.name, row.team])) row,
        ];
        return ResponsivePageBody(
          edgeToEdge: true,
          child: Builder(
            builder: (context) => RefreshIndicator.adaptive(
              onRefresh: cubit.load,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: PageInsets.list(context),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverList.list(
                          children: [
                            YearStepper(
                              year: state.year,
                              onChanged: cubit.load,
                            ),
                            const SizedBox(height: 12),
                            if (state.error != null)
                              AppErrorBanner(state.error!, onRetry: cubit.load),
                            if (report == null) ...[
                              if (state.loading)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 48),
                                  child: Center(child: AppSpinner()),
                                ),
                            ] else
                              ..._summary(context, state, report),
                          ],
                        ),
                        if (report != null)
                          if (rows.isEmpty)
                            const SliverToBoxAdapter(
                              child: AppHint('Никого не нашли'),
                            )
                          else
                            SliverList.separated(
                              itemCount: rows.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, index) =>
                                  _EmployeeCard(rows[index]),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );

  List<Widget> _summary(
    BuildContext context,
    VacationAnalyticsState state,
    VacationReport report,
  ) {
    final conflicts = _allConflicts
        ? report.conflicts
        : report.conflicts.take(_conflictsShown).toList();
    final people = report.employees.length;
    return [
      AppHint(
        '$people ${vacationPlural(people, 'сотрудник', 'сотрудника', 'сотрудников')}'
        ' · ${report.teamCount} '
        '${vacationPlural(report.teamCount, 'команда', 'команды', 'команд')}',
      ),
      if (state.teamsMissing) ...[
        const SizedBox(height: 6),
        const AppHint(
          'Состав команд вам недоступен, поэтому показана только вся компания.',
        ),
      ],
      const SizedBox(height: 12),
      _Figures(report),
      const VacationSectionTitle('Нагрузка по месяцам'),
      const AppHint(
        'Доля рабочих дней вне офиса, в процентах: отпуск, больничный и '
        'неоплачиваемый. Красным отмечен месяц, где в среднем отсутствует '
        'больше $teamLimitPercent% команды.',
      ),
      const SizedBox(height: 10),
      VacationCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, row) in report.load.indexed) ...[
              if (index > 0) const SizedBox(height: 12),
              _LoadStrip(row),
            ],
          ],
        ),
      ),
      const VacationSectionTitle('Конфликты по лимиту'),
      if (conflicts.isEmpty)
        const AppHint('Таких периодов нет')
      else ...[
        const AppHint(
          'В команде одновременно отсутствует больше $teamLimitPercent% людей.',
        ),
        for (final conflict in conflicts) ...[
          const SizedBox(height: 8),
          _ConflictCard(conflict),
        ],
        if (report.conflicts.length > conflicts.length)
          TextButton(
            onPressed: () => setState(() => _allConflicts = true),
            child: Text('Показать все ${report.conflicts.length}'),
          ),
      ],
      const VacationSectionTitle('Где можно ставить отпуск'),
      AppHint(
        report.freeWeeks.isEmpty
            ? 'В этом году недель для оценки не осталось.'
            : report.looksAhead
            ? 'Самые свободные недели до конца года.'
            : 'Самые свободные недели этого года.',
      ),
      if (report.freeWeeks.isNotEmpty) ...[
        const SizedBox(height: 8),
        VacationCard(
          child: Column(
            children: [
              for (final (index, week) in report.freeWeeks.indexed) ...[
                if (index > 0) const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        shortVacationRange(week.from, week.to),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: AppHint(
                        week.personDays == 0
                            ? 'никто не отсутствует'
                            : '${week.personDays} чел.-дн.',
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
      const VacationSectionTitle('Сотрудники'),
      AppSearchField(
        controller: _search,
        hint: 'Имя или команда',
        onChanged: (query) => setState(() => _query = query),
      ),
      const SizedBox(height: 10),
    ];
  }
}

class _Figures extends StatelessWidget {
  const _Figures(this.report);

  final VacationReport report;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final conflicts = report.conflicts.length;
    final idle = report.withoutVacation;
    final figures = [
      ('${report.vacationDays}', 'рабочих дней отпуска', null),
      (
        report.averageVacation.toStringAsFixed(1).replaceAll('.', ','),
        'в среднем на человека, норма $vacationQuotaDays',
        null,
      ),
      (
        '$conflicts',
        '${vacationPlural(conflicts, 'период', 'периода', 'периодов')} выше '
            'лимита команды',
        conflicts > 0 ? scheme.error : null,
      ),
      (
        '$idle',
        '${vacationPlural(idle, 'сотрудник', 'сотрудника', 'сотрудников')} '
            'без отпуска',
        null,
      ),
      ('${report.sickDays}', 'рабочих дней больничных', null),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 640 ? figures.length : 2;
        return Column(
          children: [
            for (var row = 0; row < figures.length; row += columns) ...[
              if (row > 0) const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, (value, label, color))
                        in figures.skip(row).take(columns).indexed) ...[
                      if (index > 0) const SizedBox(width: 8),
                      Expanded(
                        child: VacationCard(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                value,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: color ?? scheme.onSurface,
                                ),
                              ),
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _LoadStrip extends StatelessWidget {
  const _LoadStrip(this.row);

  final LoadRow row;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(row.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (month, cell) in row.months.indexed) ...[
              if (month > 0) const SizedBox(width: 2),
              Expanded(
                child: _LoadTile(month: month, cell: cell),
              ),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            for (final (month, name) in ruMonthsShort.indexed) ...[
              if (month > 0) const SizedBox(width: 2),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name == 'мая' ? 'май' : name,
                    style: TextStyle(
                      fontSize: 10,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _LoadTile extends StatelessWidget {
  const _LoadTile({required this.month, required this.cell});

  final int month;
  final LoadCell cell;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = (cell.share * 100).round();
    final tone = cell.over ? scheme.error : scheme.primary;
    final fill = cell.share <= 0
        ? scheme.surfaceContainerHighest
        : Color.alphaBlend(
            tone.withValues(alpha: (cell.share * 1.6 + 0.12).clamp(0.12, 1)),
            scheme.surface,
          );
    final dark = ThemeData.estimateBrightnessForColor(fill) == Brightness.dark;
    return Tooltip(
      message: '${ruMonths[month]}: $percent%',
      child: Container(
        height: 28,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(5),
        ),
        child: cell.share <= 0
            ? null
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  percent == 0 ? '<1' : '$percent',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: dark ? Colors.white : Colors.black87,
                  ),
                ),
              ),
      ),
    );
  }
}

class _ConflictCard extends StatelessWidget {
  const _ConflictCard(this.conflict);

  final TeamConflict conflict;

  static String _span(AbsenceSpan span) {
    final range = shortVacationRange(span.from, span.to);
    return switch (span.kind) {
      AbsenceKey.sick => 'больничный $range',
      AbsenceKey.dayOff => 'неоплачиваемый $range',
      _ => range,
    };
  }

  @override
  Widget build(BuildContext context) => VacationCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    conflict.team,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(shortVacationRange(conflict.from, conflict.to)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AppTag(
              label: '${conflict.away} из ${conflict.size}',
              color: Theme.of(context).colorScheme.error,
            ),
          ],
        ),
        for (final person in conflict.people) ...[
          const SizedBox(height: 8),
          Text(person.name, style: const TextStyle(fontSize: 13.5)),
          AppHint(person.spans.map(_span).join(', ')),
        ],
      ],
    ),
  );
}

class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard(this.row);

  final EmployeeVacation row;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warning = toneColor(LeaveTone.pending);
    return VacationCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(row.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          AppHint(row.team),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              minHeight: 6,
              value: (row.vacationDays / vacationQuotaDays).clamp(0, 1),
              color: row.overQuota ? scheme.error : scheme.primary,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            [
              'Отпуск ${row.vacationDays} дн.',
              row.remaining < 0
                  ? 'сверх нормы ${-row.remaining}'
                  : 'осталось ${row.remaining}',
              if (row.sickDays > 0) 'больничный ${row.sickDays}',
              if (row.dayOffDays > 0) 'неоплачиваемый ${row.dayOffDays}',
            ].join(' · '),
            style: const TextStyle(fontSize: 12.5),
          ),
          if (row.noVacation || row.shortBlock || row.overQuota) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (row.noVacation)
                  AppTag(label: 'не запланирован', color: warning),
                if (row.shortBlock)
                  AppTag(
                    label: 'нет 14 непрерывных дн.',
                    color: scheme.primary,
                  ),
                if (row.overQuota)
                  AppTag(label: 'больше нормы', color: scheme.error),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
