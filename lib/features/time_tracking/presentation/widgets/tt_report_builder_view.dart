import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_report_filters.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/tt_report_logic.dart';
import '../bloc/tt_report_builder_cubit.dart';
import '../tt_report_ui.dart';
import 'tt_entry_log_sheet.dart';
import 'tt_preview_sheets.dart';
import 'tt_report_controls.dart';
import 'tt_report_kpi.dart';
import 'tt_report_row_card.dart';
import 'tt_report_user_picker_sheet.dart';

class TtReportBuilderView extends StatefulWidget {
  const TtReportBuilderView({
    super.key,
    required this.onPreview,
    required this.onOpenReviews,
    required this.waiting,
    this.save = saveTtReportFile,
  });

  final ValueChanged<TtReportPreviewArgs> onPreview;
  final VoidCallback onOpenReviews;
  final int waiting;
  final TtReportFileSaver save;

  @override
  State<TtReportBuilderView> createState() => _TtReportBuilderViewState();
}

class _TtReportBuilderViewState extends State<TtReportBuilderView> {
  TtReportBuilderCubit get _cubit => context.read();

  Future<void> _group() async {
    final filters = _cubit.state.filters;
    final next = await showAppActionSheet<TtReportGroupBy>(
      context: context,
      icon: Icons.segment_rounded,
      caption: 'Отчёты',
      title: 'Группировка',
      actions: [
        for (final g in filters.type.groups)
          AppSheetActionItem(
            value: g,
            icon: switch (g) {
              TtReportGroupBy.projects => Icons.folder_outlined,
              TtReportGroupBy.clients => Icons.business_outlined,
              TtReportGroupBy.tasks => Icons.checklist_rounded,
              TtReportGroupBy.categories => Icons.category_outlined,
              TtReportGroupBy.team => Icons.groups_outlined,
            },
            label: g.label,
            selected: g == filters.groupBy,
          ),
      ],
    );
    if (next == null || !mounted) return;
    await _cubit.apply(_cubit.state.filters.copyWith(groupBy: next));
  }

  Future<void> _filters() async {
    final state = _cubit.state;
    final next = await showAppSheet<TtReportFilters>(
      context: context,
      builder: (_) => _FiltersSheet(filters: state.filters, users: state.users),
    );
    if (next != null && mounted) await _cubit.apply(next);
  }

  Future<void> _more() async {
    final format = await pickTtExportFormat(context);
    if (format == null || !mounted) return;
    await exportTtReport(context, _cubit.export(format), widget.save);
  }

  Future<void> _submit(TtReportRow row) async {
    final range = _cubit.state.filters.range;
    final ok = await showAppConfirmSheet(
      context: context,
      icon: Icons.send_outlined,
      caption: 'Согласование',
      title: 'Отправить отчёт на согласование?',
      message:
          '${row.title}\n${ttPeriodLabel(range.dateFrom, range.dateTo)}\n\n'
          'Отчёт уйдёт партнёрам проекта на проверку и подпись.',
      confirmLabel: 'Отправить',
    );
    if (ok && mounted) await _cubit.submit(row);
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<TtReportBuilderCubit, TtReportBuilderState>(
        builder: (context, state) {
          final filters = state.filters;
          final header = _header(state);
          final rows = state.loading || state.error != null
              ? const <TtReportRow>[]
              : state.visibleRows;
          final more = rows.isNotEmpty && state.hasMore && !state.isSearch;
          return RefreshIndicator.adaptive(
            onRefresh: _cubit.refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                12,
                0,
                12,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              itemCount: 1 + rows.length + (more ? 1 : 0),
              itemBuilder: (_, i) {
                if (i == 0) return header;
                if (i > rows.length) {
                  return TtMoreButton(
                    busy: state.loadingMore,
                    onPressed: _cubit.loadMore,
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _row(rows[i - 1], state, filters),
                );
              },
            ),
          );
        },
      );

  Widget _row(
    TtReportRow row,
    TtReportBuilderState state,
    TtReportFilters filters,
  ) {
    final time = filters.type == TtReportType.time;
    final projects = time && filters.groupBy == TtReportGroupBy.projects;
    final clients = time && filters.groupBy == TtReportGroupBy.clients;
    final opens =
        projects && row.projectId.isNotEmpty ||
        clients && row.clientId.isNotEmpty;
    final people = TtPeople(state.usersById);
    return TtReportRowCard(
      key: ValueKey(
        '${filters.type.name}-${filters.groupBy?.name}-${row.projectId}-'
        '${row.clientId}-${row.userId}-${row.title}-${row.currency}',
      ),
      type: filters.type,
      row: row,
      people: people,
      badge: projects ? state.badgeOf(row.projectId) : TtRowBadge.none,
      stage: projects
          ? ttReviewStage(state.reviewOf(row.projectId), _cubit.user)
          : TtReviewStage.none,
      submitting: state.submitting.contains(row.projectId),
      onOpen: opens ? () => widget.onPreview(_cubit.previewArgs(row)) : null,
      onPerson: (person) => showTtEntryLog(
        context,
        person: person,
        people: people,
        title: row.title,
      ),
      onSubmitForReview:
          projects && row.projectId.isNotEmpty && _cubit.canSubmit
          ? () => _submit(row)
          : null,
    );
  }

  Widget _header(TtReportBuilderState state) {
    final scheme = Theme.of(context).colorScheme;
    final filters = state.filters;
    final filterCount =
        (filters.userIds.isEmpty ? 0 : 1) +
        (filters.onlyMyProjects ? 1 : 0) +
        (filters.includeFixedFee ? 0 : 1) +
        (filters.confirmedOnly ? 1 : 0);
    final count = state.isSearch
        ? state.visibleRows.length
        : state.totalEntries;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.waiting > 0) ...[
          _WaitingBanner(count: widget.waiting, onTap: widget.onOpenReviews),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: TtReportPeriodBar(
                filters: filters,
                today: _cubit.today,
                onChanged: _cubit.apply,
              ),
            ),
            const SizedBox(width: 8),
            AppToolButton(
              icon: Icons.tune_rounded,
              tooltip: 'Фильтры',
              badge: filterCount,
              onPressed: _filters,
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (state.loading)
          const TtLoadingBlock()
        else if (state.error != null)
          TtReportFailure(text: state.error!, onRetry: _cubit.load)
        else ...[
          TtReportKpi(
            type: filters.type,
            totals: state.visibleTotals,
            rows: state.visibleRows,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              if (filters.type.groups.isNotEmpty)
                TextButton.icon(
                  onPressed: _group,
                  iconAlignment: IconAlignment.end,
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onSurface,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const AppIcon(Icons.expand_more_rounded, size: 18),
                  label: Text(filters.groupBy?.label ?? ''),
                )
              else
                const Padding(
                  padding: EdgeInsets.fromLTRB(6, 14, 6, 14),
                  child: Text(
                    'Проекты',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              if (state.searching)
                const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: SizedBox.square(
                    dimension: 14,
                    child: AppSpinner(strokeWidth: 2),
                  ),
                )
              else
                AppHint('$count'),
              const Spacer(),
              TextButton.icon(
                onPressed: () => widget.onPreview(_cubit.previewArgs()),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                icon: const AppIcon(Icons.visibility_outlined, size: 17),
                label: const Text('Превью'),
              ),
              if (state.exporting)
                const SizedBox.square(
                  dimension: 40,
                  child: Center(
                    child: SizedBox.square(
                      dimension: 18,
                      child: AppSpinner(strokeWidth: 2),
                    ),
                  ),
                )
              else
                IconButton(
                  onPressed: _more,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Скачать',
                  color: scheme.primary,
                  icon: const AppIcon(Icons.download_rounded, size: 21),
                ),
            ],
          ),
          if (state.visibleRows.isEmpty)
            AppEmptyState(
              icon: state.isSearch
                  ? Icons.search_off_rounded
                  : Icons.insert_chart_outlined_rounded,
              title: state.isSearch
                  ? 'Ничего не найдено'
                  : state.noMyProjects
                  ? 'У вас нет своих проектов'
                  : 'Нет данных за период',
              text: state.isSearch
                  ? 'Измените запрос или сбросьте поиск'
                  : filterCount > 0
                  ? 'Попробуйте изменить фильтры или период'
                  : null,
            ),
        ],
      ],
    );
  }
}

class _WaitingBanner extends StatelessWidget {
  const _WaitingBanner({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = context.readableInk(ttReportAmber);
    return Material(
      color: ttReportAmber.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
          child: Row(
            children: [
              AppIcon(Icons.draw_outlined, size: 19, color: ink),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${ttPlural(count, 'отчёт ждёт', 'отчёта ждут', 'отчётов ждут')} '
                  'вашей подписи',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ),
              AppIcon(Icons.chevron_right_rounded, size: 20, color: ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _FiltersSheet extends StatefulWidget {
  const _FiltersSheet({required this.filters, required this.users});

  final TtReportFilters filters;
  final List<TtReportFilterUser> users;

  @override
  State<_FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<_FiltersSheet> {
  late TtReportFilters _filters = widget.filters;

  Future<void> _users() async {
    final next = await pickTtReportUsers(
      context,
      users: widget.users,
      selected: _filters.userIds,
    );
    if (next != null && mounted) {
      setState(() => _filters = _filters.copyWith(userIds: next));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ids = _filters.userIds;
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.tune_rounded,
        caption: 'Отчёты',
        title: 'Фильтры',
        trailing: TextButton(
          onPressed: () => setState(
            () => _filters = _filters.copyWith(
              userIds: const [],
              onlyMyProjects: false,
              includeFixedFee: true,
              partnerScope: TtPartnerScope.all,
            ),
          ),
          child: const Text('Сбросить'),
        ),
        onClose: () => Navigator.of(context).pop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppLabeledField(
            label: 'Сотрудники',
            child: AppPickerField(
              value: ids.isEmpty
                  ? null
                  : ids.length == 1
                  ? TtPeople({
                      for (final u in widget.users) u.id: u,
                    }).name(ids.first)
                  : 'Выбрано: ${ids.length}',
              placeholder: 'Все сотрудники',
              leading: Icons.people_outline_rounded,
              onTap: _users,
              onClear: () => setState(
                () => _filters = _filters.copyWith(userIds: const []),
              ),
            ),
          ),
          TtSwitchRow(
            title: 'Только мои проекты',
            hint: 'Проекты, к которым у вас есть доступ',
            value: _filters.onlyMyProjects,
            onChanged: (v) =>
                setState(() => _filters = _filters.copyWith(onlyMyProjects: v)),
          ),
          if (_filters.type == TtReportType.time)
            TtSwitchRow(
              title: 'Проекты с фиксированной оплатой',
              value: _filters.includeFixedFee,
              onChanged: (v) => setState(
                () => _filters = _filters.copyWith(includeFixedFee: v),
              ),
            ),
          if (_filters.section.isPartnerScoped)
            TtSwitchRow(
              title: 'Только подтверждённые партнёрами',
              value: _filters.partnerScope == TtPartnerScope.confirmed,
              onChanged: (v) => setState(
                () => _filters = _filters.copyWith(
                  partnerScope: v
                      ? TtPartnerScope.confirmed
                      : TtPartnerScope.all,
                ),
              ),
            ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Применить',
        onPrimary: () => Navigator.of(context).pop(_filters),
      ),
    );
  }
}

class TtSwitchRow extends StatelessWidget {
  const TtSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final String title;
  final String? hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (hint != null) AppHint(hint!),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch.adaptive(value: value, onChanged: onChanged),
          ],
        ),
      ),
    ),
  );
}
