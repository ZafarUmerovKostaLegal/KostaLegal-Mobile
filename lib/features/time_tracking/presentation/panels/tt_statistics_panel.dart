import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_search_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../admin/domain/admin_logic.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../../file_manager/presentation/files_ui.dart';
import '../../domain/entities/tt_statistics.dart';
import '../../domain/repositories/time_tracking_repository.dart';
import '../../domain/repositories/tt_statistics_repository.dart';
import '../../domain/tt_statistics_logic.dart';
import '../bloc/tt_statistics_cubit.dart';
import '../tt_projects_ui.dart';
import '../widgets/tt_project_dashboard.dart';
import '../widgets/tt_report_controls.dart';

class TtStatisticsPanel extends StatelessWidget {
  const TtStatisticsPanel({
    super.key,
    required this.repository,
    required this.tracking,
    required this.userId,
    this.today,
  });

  final TtStatisticsRepository repository;
  final TimeTrackingRepository tracking;
  final int userId;
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final today = this.today ?? DateTime.now();
    return BlocProvider(
      create: (_) => TtStatisticsCubit(
        repository: repository,
        tracking: tracking,
        userId: userId,
        today: today,
      )..load(),
      child: _StatisticsView(today: today),
    );
  }
}

class _StatisticsView extends StatefulWidget {
  const _StatisticsView({required this.today});

  final DateTime today;

  @override
  State<_StatisticsView> createState() => _StatisticsViewState();
}

class _StatisticsViewState extends State<_StatisticsView> {
  final _search = TextEditingController();

  TtStatisticsCubit get _cubit => context.read();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static IconData _icon(StatsKind kind) => switch (kind) {
    StatsKind.project => Icons.folder_outlined,
    StatsKind.team => Icons.groups_outlined,
    StatsKind.person => Icons.person_outline_rounded,
  };

  void _show(StatsKind kind) {
    _search.clear();
    _cubit.show(kind);
  }

  Future<void> _choose(TtStatisticsState state) async {
    final options = state.options;
    if (options == null) {
      if (!state.subjectsLoading) await _cubit.load();
      return;
    }
    final subject = await showAppSearchSheet<StatsSubject>(
      context: context,
      title: state.kind.label,
      icon: _icon(state.kind),
      searchHint: 'Поиск по названию',
      emptyText: options.isEmpty ? 'Список пуст' : 'Ничего не нашли',
      search: (query) => searchSubjects(options, query),
      itemBuilder: (_, subject, onTap) => AppSheetAction(
        icon: _icon(state.kind),
        label: subject.name,
        hint: subject.note.isEmpty ? null : subject.note,
        selected: subject == state.subject,
        trailing: subject == state.subject ? null : const SizedBox.shrink(),
        onTap: onTap,
      ),
    );
    if (subject == null || !mounted) return;
    _search.clear();
    await _cubit.choose(subject);
  }

  @override
  Widget build(BuildContext context) => ResponsivePageBody(
    edgeToEdge: true,
    child: BlocBuilder<TtStatisticsCubit, TtStatisticsState>(
      builder: (context, state) {
        final report = state.report;
        final rows = searchStatsRows(report?.rows ?? const [], _search.text);
        final withPeriod = statsRowsSpanMonths(report?.rows ?? const []);
        return Column(
          children: [
            const SizedBox(height: 10),
            PageGutter(
              child: AppSegmentedControl<StatsKind>(
                showSelectedIcon: false,
                segments: [
                  for (final kind in StatsKind.values)
                    ButtonSegment(value: kind, label: Text(kind.plural)),
                ],
                selected: {state.kind},
                onSelectionChanged: (value) => _show(value.first),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FilesList(
                loading: state.loading,
                error: state.error,
                onRefresh: _cubit.load,
                count: rows.length,
                header: [
                  AppPickerField(
                    value: state.subject?.name,
                    placeholder: state.subjectsLoading
                        ? 'Загружаем список…'
                        : switch (state.kind) {
                            StatsKind.project => 'Проект не выбран',
                            StatsKind.team => 'Команда не выбрана',
                            StatsKind.person => 'Сотрудник не выбран',
                          },
                    leading: _icon(state.kind),
                    onTap: () => _choose(state),
                  ),
                  const SizedBox(height: 8),
                  TtReportPeriodBar(
                    caption: 'Статистика',
                    filters: state.period,
                    today: widget.today,
                    onChanged: _cubit.setPeriod,
                  ),
                  const SizedBox(height: 10),
                  if (report != null && report.total > 0) ...[
                    _StatsOverview(
                      kind: state.kind,
                      report: report,
                      loadingMore: state.loadingMore,
                    ),
                    const SizedBox(height: 14),
                    AppSectionTitle('Подробно · ${report.total}'),
                    AppSearchField(
                      controller: _search,
                      hint: 'Имя, проект или задача',
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    if (state.loadingMore)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child: AppHint('Загружаем остальные записи…'),
                      )
                    else if (!report.complete)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: AppHint(
                          'Показаны не все записи, а ${report.rows.length} с '
                          'наибольшими часами. Чтобы увидеть все, сузьте период.',
                        ),
                      ),
                  ],
                ],
                empty: _empty(state),
                builder: (context, index) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _RowCard(
                    row: rows[index],
                    kind: state.kind,
                    withPeriod: withPeriod,
                    shared: report?.summary.money != null,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _empty(TtStatisticsState state) {
    if (state.subject == null) {
      if (state.subjectsLoading) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: AppSpinner()),
        );
      }
      return (state.options?.isEmpty ?? false)
          ? AppEmptyState(
              icon: _icon(state.kind),
              title: 'Выбирать пока не из чего',
              text: switch (state.kind) {
                StatsKind.project => 'У вас нет доступа ни к одному проекту.',
                StatsKind.team => 'Команд, доступных вам, нет.',
                StatsKind.person => 'Сотрудников, доступных вам, нет.',
              },
            )
          : AppEmptyState(
              icon: Icons.insights_outlined,
              title: 'Выберите, что посмотреть',
              text: 'Покажем часы, суммы и график за выбранный период.',
              action: FilledButton(
                style: appButtonStyle,
                onPressed: () => _choose(state),
                child: Text(switch (state.kind) {
                  StatsKind.project => 'Выбрать проект',
                  StatsKind.team => 'Выбрать команду',
                  StatsKind.person => 'Выбрать сотрудника',
                }),
              ),
            );
    }
    return (state.report?.total ?? 0) == 0
        ? const AppEmptyState(
            icon: Icons.insights_outlined,
            title: 'Часов за период нет',
            text:
                'Если вы партнёр, здесь видны только часы сотрудников ваших команд.',
          )
        : const AppEmptyState(
            icon: Icons.search_off_rounded,
            title: 'Ничего не нашли',
          );
  }
}

class _StatsOverview extends StatelessWidget {
  const _StatsOverview({
    required this.kind,
    required this.report,
    required this.loadingMore,
  });

  final StatsKind kind;
  final StatsReport report;
  final bool loadingMore;

  @override
  Widget build(BuildContext context) {
    final summary = report.summary;
    final bars = statsBars(report.days);
    final pace = statsPace(report.days);
    final shares = [
      if (kind != StatsKind.person) ('По сотрудникам', report.people),
      if (kind != StatsKind.project) ('По проектам', report.projects),
      if (kind == StatsKind.person) ('По клиентам', report.clients),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          child: AdminStats([
            AdminStat(formatHours(summary.hours), 'Всего часов'),
            AdminStat(formatHours(summary.billableHours), 'Оплачиваемые'),
            AdminStat(formatHours(summary.nonBillableHours), 'Прочие'),
          ]),
        ),
        const SizedBox(height: 8),
        AdminCard(child: _money(context)),
        if (bars.isNotEmpty) ...[
          const SizedBox(height: 8),
          AdminCard(
            child: HoursChart(
              bars,
              key: ValueKey(Object.hashAll(report.days)),
              note: pace == null
                  ? null
                  : 'В среднем ${formatHours(pace.average)} ч за день с '
                        'записями, максимум ${formatHours(pace.peak.hours)} ч '
                        '(${formatDay(toIsoDay(pace.peak.date))})',
            ),
          ),
        ],
        for (final (title, items) in shares)
          if (items.isNotEmpty) ...[
            const SizedBox(height: 8),
            AdminCard(
              child: _Shares(key: ValueKey(title), title: title, items: items),
            ),
          ],
      ],
    );
  }

  Widget _money(BuildContext context) {
    final summary = report.summary;
    final exact = summary.money;
    final byCurrency = exact ?? statsMoneyByCurrency(report.rows);
    final mixed = byCurrency.length > 1;
    final project = kind == StatsKind.project;
    String amounts(double Function(StatsMoney money) value) {
      final parts = [
        for (final money in byCurrency)
          if (value(money) != 0) formatMoney(value(money), money.currency),
      ];
      return parts.isEmpty ? '0' : parts.join('\n');
    }

    final note = !mixed || exact != null
        ? null
        : loadingMore
        ? 'считаем по всем записям…'
        : [
            if (!report.complete) 'по показанным записям',
            if (summary.packageFees > 0) 'без абонентской платы по пакетам',
          ].join(', ');
    return Column(
      children: [
        ValueRow(
          'Начислено',
          mixed
              ? amounts((money) => money.amount)
              : formatMoney(summary.amount, summary.currency),
          note: note == null || note.isEmpty ? null : note,
        ),
        ValueRow(
          project || exact != null ? 'Получено' : 'Оплачено по проектам',
          mixed
              ? amounts((money) => money.paid)
              : formatMoney(summary.paid, summary.paidCurrency),
          note: project
              ? null
              : exact != null
              ? 'доля в оплате проектов по часам'
              : 'вся оплата проектов, а не доля '
                    '${kind == StatsKind.team ? 'команды' : 'сотрудника'}',
        ),
        if ((project || exact != null) && !mixed)
          ValueRow(
            'Получено за час',
            formatMoney(summary.paidPerHour, summary.paidCurrency),
          ),
      ],
    );
  }
}

class _Shares extends StatefulWidget {
  const _Shares({super.key, required this.title, required this.items});

  final String title;
  final List<StatsShare> items;

  @override
  State<_Shares> createState() => _SharesState();
}

class _SharesState extends State<_Shares> {
  static const _short = 5;

  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = widget.items;
    final top = items.map((item) => item.hours).reduce(max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: adminTitleStyle(context)),
        for (final item in _all ? items : items.take(_short)) ...[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: adminNoteStyle(
                    context,
                  ).copyWith(fontSize: 13.5, color: scheme.onSurface),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${formatHours(item.hours)} ч',
                style: adminTitleStyle(context).copyWith(fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: top <= 0 ? 0 : item.hours / top,
              minHeight: 5,
              backgroundColor: scheme.surfaceContainerHighest,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'оплачиваемых ${formatHours(item.billableHours)}',
            style: adminNoteStyle(context),
          ),
        ],
        if (_all && items.length == StatsShare.serverLimit) ...[
          const SizedBox(height: 10),
          const AppHint('Показаны ${StatsShare.serverLimit} самых крупных.'),
        ],
        if (items.length > _short)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _all = !_all),
              child: Text(_all ? 'Свернуть' : 'Показать ещё'),
            ),
          ),
      ],
    );
  }
}

class _RowCard extends StatelessWidget {
  const _RowCard({
    required this.row,
    required this.kind,
    required this.withPeriod,
    required this.shared,
  });

  final StatsRow row;
  final StatsKind kind;
  final bool withPeriod;
  final bool shared;

  @override
  Widget build(BuildContext context) {
    final (title, note) = statsRowText(row, kind, withPeriod: withPeriod);
    final paid = (kind == StatsKind.project || shared) && row.paid > 0;
    return AdminCard(
      child: LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: adminTitleStyle(context)),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(note, style: adminNoteStyle(context)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${formatHours(row.hours)} ч',
                    style: adminTitleStyle(context),
                  ),
                  if (row.amount > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      formatMoney(row.amount, row.currency),
                      textAlign: TextAlign.end,
                      style: adminNoteStyle(context),
                    ),
                  ],
                  if (paid) ...[
                    const SizedBox(height: 2),
                    Text(
                      'получено ${formatMoney(row.paid, row.paidCurrency)}',
                      textAlign: TextAlign.end,
                      style: adminNoteStyle(context),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
