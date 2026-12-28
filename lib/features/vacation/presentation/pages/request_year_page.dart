import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/utils/vacation_logic.dart';
import '../../domain/utils/year_calendar.dart';
import '../bloc/request_year_cubit.dart';
import '../vacation_env.dart';
import '../vacation_ui.dart';
import '../widgets/request_year_grid.dart';
import '../widgets/year_stepper.dart';

Future<void> openRequestYear(
  BuildContext context,
  VacationEnv env,
  LeaveRequest request,
) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute(
    builder: (_) => BlocProvider(
      create: (_) =>
          RequestYearCubit(env.repository, env.schedule, request)..load(),
      child: const RequestYearPage(),
    ),
  ),
);

class RequestYearPage extends StatelessWidget {
  const RequestYearPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<RequestYearCubit>();
    final state = cubit.state;
    final error = state.error;
    return Scaffold(
      appBar: AppBar(title: const Text('Календарь года')),
      body: ResponsivePageBody(
        edgeToEdge: true,
        child: ListView(
          padding: PageInsets.list(context),
          children: [
            _Header(request: cubit.request),
            const SizedBox(height: 12),
            YearStepper(year: state.year, onChanged: cubit.setYear),
            if (state.year != yearOf(cubit.request.dateFrom))
              Center(
                child: TextButton(
                  onPressed: () =>
                      cubit.setYear(yearOf(cubit.request.dateFrom)),
                  child: const Text('К заявке'),
                ),
              ),
            const SizedBox(height: 12),
            if (state.loading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: AppSpinner()),
              )
            else if (error != null)
              AppErrorBanner(error, onRetry: cubit.load)
            else
              ..._content(context, cubit, state),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    RequestYearCubit cubit,
    RequestYearState state,
  ) {
    final marks = state.shownMarks;
    final runs = ownRuns(marks);
    final clashes = state.clashDays;
    return [
      if (!state.inSchedule) ...[
        AppHint(
          'Сотрудник ещё не в графике на ${state.year} год. Показан период '
          'заявки, остальные отметки появятся после добавления в график.',
        ),
        const SizedBox(height: 12),
      ],
      _Legend(state: state, onToggle: cubit.toggleKind),
      if (state.hasPeers) ...[
        const SizedBox(height: 10),
        _PeerControls(state: state, cubit: cubit, clashes: clashes),
      ],
      const SizedBox(height: 12),
      YearOverview(
        year: state.year,
        month: state.month,
        marks: marks,
        peers: state.shownPeers,
        onMonth: cubit.setMonth,
      ),
      const SizedBox(height: 12),
      MonthBoard(
        year: state.year,
        month: state.month,
        marks: marks,
        peers: state.shownPeers,
        selected: state.day,
        onDay: cubit.select,
        onMonth: cubit.setMonth,
      ),
      if (state.day case final day?) ...[
        const SizedBox(height: 12),
        _DayCard(
          day: day,
          mark: marks[day],
          peers: state.peers,
          runs: runs,
          name: cubit.request.employeeName,
        ),
      ],
      if (state.hasPeers) ...[
        VacationSectionTitle('${ruMonths[state.month - 1]} · коллеги'),
        _PeerList(
          people: state.monthPeers,
          empty: 'Коллеги в этом месяце на месте',
          onPick: cubit.select,
        ),
        VacationSectionTitle('Пересечения за ${state.year}'),
        _PeerList(
          people: state.overlaps,
          empty: 'Отсутствия сотрудника ни с кем не пересекаются',
          onPick: cubit.select,
        ),
      ],
      VacationSectionTitle('Периоды за ${state.year}'),
      if (runs.isEmpty)
        const AppHint('Нет отмеченных периодов')
      else
        for (final run in runs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: VacationCard(
              onTap: () => cubit.select(run.range.from),
              child: Row(
                children: [
                  AbsenceKindBadge(kindKey: run.range.kind, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          absenceKeyLabel(run.range.kind),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${formatVacationRange(run.range.from, run.range.to)}'
                          '${run.inRequest ? ' · по заявке' : ''}',
                          style: _muted(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    daysWord(run.range.days),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
      const SizedBox(height: 16),
    ];
  }
}

TextStyle _muted(BuildContext context) => TextStyle(
  color: Theme.of(context).colorScheme.onSurfaceVariant,
  fontSize: 12.5,
);

class _Header extends StatelessWidget {
  const _Header({required this.request});

  final LeaveRequest request;

  @override
  Widget build(BuildContext context) {
    final waiting = leaveWaitingFor(request);
    return VacationCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            request.employeeName,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          if (request.employeePosition case final position?)
            Text(position, style: _muted(context)),
          const SizedBox(height: 8),
          Text(
            'Заявка #${request.id}: '
            '${leaveKindLabel(request.kind, request.kindCode)} · '
            '${formatVacationRange(request.dateFrom, request.dateTo)} · '
            '${daysWord(request.daysCount)}',
          ),
          const SizedBox(height: 8),
          LeaveStatusPill(request: request),
          if (waiting != null) ...[
            const SizedBox(height: 6),
            Text('Ждёт решения: $waiting', style: _muted(context)),
          ],
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.state, required this.onToggle});

  final RequestYearState state;
  final ValueChanged<AbsenceKey> onToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final counts = state.kindCounts;
    return Material(
      type: MaterialType.transparency,
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final kind in AbsenceKey.values)
            if (counts[kind] case final count?)
              FilterChip(
                selected: !state.hiddenKinds.contains(kind),
                showCheckmark: false,
                avatar: AppIcon(
                  absenceIcon(kind),
                  size: 16,
                  color: state.hiddenKinds.contains(kind)
                      ? scheme.outline
                      : context.readableInk(absenceColor(kind)),
                ),
                selectedColor: vacationSoft(context, absenceColor(kind)),
                label: Text('${absenceKeyLabel(kind)} · $count'),
                tooltip: state.hiddenKinds.contains(kind)
                    ? 'Показать'
                    : 'Скрыть',
                onSelected: (_) => onToggle(kind),
              ),
        ],
      ),
    );
  }
}

class _PeerControls extends StatelessWidget {
  const _PeerControls({
    required this.state,
    required this.cubit,
    required this.clashes,
  });

  final RequestYearState state;
  final RequestYearCubit cubit;
  final int clashes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return VacationCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Отсутствия коллег',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Switch.adaptive(
                  value: state.showPeers,
                  onChanged: cubit.setPeers,
                ),
              ],
            ),
          ),
          if (state.showPeers) ...[
            if (state.team != null) ...[
              const SizedBox(height: 8),
              AppSegmentedControl<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Все')),
                  ButtonSegment(value: true, label: Text('Команда')),
                ],
                selected: {state.onlyTeam},
                showSelectedIcon: false,
                onSelectionChanged: (value) => cubit.setOnlyTeam(value.first),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Нет на месте:', style: _muted(context)),
                for (final (index, label) in const [
                  '1',
                  '2',
                  '3–4',
                  '5+',
                ].indexed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: peerLoadColor(scheme, index + 1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(label, style: _muted(context)),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                AppIcon(
                  clashes > 0
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 18,
                  color: context.readableInk(
                    toneColor(
                      clashes > 0 ? LeaveTone.pending : LeaveTone.positive,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    clashes > 0
                        ? 'Пересечения: ${daysWord(clashes)}'
                        : 'Пересечений нет',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.day,
    required this.mark,
    required this.peers,
    required this.runs,
    required this.name,
  });

  final String day;
  final OwnMark? mark;
  final PeerDays peers;
  final List<OwnRun> runs;
  final String name;

  @override
  Widget build(BuildContext context) {
    final mark = this.mark;
    final away = peers[day] ?? const <PeerDay>[];
    final run = runs
        .where(
          (run) =>
              run.range.from.compareTo(day) <= 0 &&
              run.range.to.compareTo(day) >= 0,
        )
        .firstOrNull;
    return VacationCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            formatVacationDate(day),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (mark == null)
            Text('Отметок у сотрудника нет', style: _muted(context))
          else
            Row(
              children: [
                AbsenceKindBadge(kindKey: mark.kind, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        absenceKeyLabel(mark.kind),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        [
                          mark.inRequest
                              ? 'В периоде заявки'
                              : 'Отметка в графике',
                          if (!mark.inSchedule) 'ещё не в графике',
                        ].join(' · '),
                        style: _muted(context),
                      ),
                      if (run != null && run.range.days > 1)
                        Text(
                          '${formatVacationRange(run.range.from, run.range.to)}'
                          ' · ${daysWord(run.range.days)}',
                          style: _muted(context),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),
          if (away.isEmpty)
            Text('Коллеги на месте', style: _muted(context))
          else ...[
            Text(
              mark == null
                  ? 'Нет на месте: ${away.length}'
                  : 'Также нет на месте: ${away.length}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            for (final peer in away)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _PeerRow(
                  peer: peer,
                  range: peerRunAround(peers, peer.userId, day),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _PeerRow extends StatelessWidget {
  const _PeerRow({required this.peer, required this.range});

  final PeerDay peer;
  final ({String from, String to}) range;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppIcon(
        absenceIcon(peer.kind),
        size: 18,
        color: context.readableInk(absenceColor(peer.kind)),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(peer.name),
            Text(
              '${absenceKeyLabel(peer.kind)} · '
              '${formatVacationRange(range.from, range.to)}',
              style: _muted(context),
            ),
          ],
        ),
      ),
    ],
  );
}

class _PeerList extends StatelessWidget {
  const _PeerList({
    required this.people,
    required this.empty,
    required this.onPick,
  });

  final List<PeerSummary> people;
  final String empty;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) return AppHint(empty);
    return VacationCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final person in people)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          person.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(daysWord(person.days), style: _muted(context)),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final range in person.ranges)
                        ActionChip(
                          avatar: AppIcon(
                            absenceIcon(range.kind),
                            size: 15,
                            color: context.readableInk(
                              absenceColor(range.kind),
                            ),
                          ),
                          tooltip: absenceKeyLabel(range.kind),
                          label: Text(
                            formatVacationRange(range.from, range.to),
                          ),
                          onPressed: () => onPick(range.from),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
