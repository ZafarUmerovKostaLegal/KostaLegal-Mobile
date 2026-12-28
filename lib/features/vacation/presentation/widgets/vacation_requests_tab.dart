import 'package:flutter/material.dart';

import '../../../../core/layout/responsive_layout.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/utils/leave_filters.dart';
import '../../domain/utils/vacation_access.dart';
import '../../domain/utils/vacation_logic.dart';
import '../bloc/vacation_cubit.dart';
import '../vacation_ui.dart';
import 'leave_filter_sheet.dart';
import 'leave_request_card.dart';
import 'leave_request_form.dart';
import 'leave_request_sheet.dart';

enum _StatusFilter { all, pending, approved, declined, cancelled }

extension on _StatusFilter {
  String get label => switch (this) {
    _StatusFilter.all => 'Все',
    _StatusFilter.pending => 'На согласовании',
    _StatusFilter.approved => 'Утверждено',
    _StatusFilter.declined => 'Отклонено',
    _StatusFilter.cancelled => 'Отменено',
  };

  bool matches(LeaveRequest r) => switch (this) {
    _StatusFilter.all => true,
    _StatusFilter.pending => isAwaitingDecision(r),
    _StatusFilter.approved => r.status == LeaveStatus.approved,
    _StatusFilter.declined => r.status == LeaveStatus.declined,
    _StatusFilter.cancelled => r.status == LeaveStatus.cancelled,
  };
}

class VacationRequestsTab extends StatefulWidget {
  const VacationRequestsTab({
    super.key,
    required this.inbox,
    required this.onRefresh,
  });

  final bool inbox;
  final Future<void> Function() onRefresh;

  @override
  State<VacationRequestsTab> createState() => _VacationRequestsTabState();
}

class _VacationRequestsTabState extends State<VacationRequestsTab> {
  late _StatusFilter _filter = widget.inbox
      ? _StatusFilter.pending
      : _StatusFilter.all;
  String _query = '';
  final _search = TextEditingController();
  bool _everything = false;
  LeaveFilters _filters = const LeaveFilters();

  void _setEverything(bool value) {
    if (value == _everything) return;
    setState(() {
      _everything = value;
      _filter = value ? _StatusFilter.all : _StatusFilter.pending;
    });
    final cubit = context.read<VacationCubit>();
    if (value && cubit.state.all == null) cubit.loadAll();
  }

  Future<void> _openFilters(List<LeaveRequest> source) async {
    final filters = await showLeaveFilterSheet(
      context,
      filters: _filters,
      options: leaveFilterOptions(source),
      kinds: context.read<VacationCubit>().state.kinds,
    );
    if (filters != null && mounted) setState(() => _filters = filters);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<VacationCubit>().state;
    final source = !widget.inbox
        ? state.mine
        : _everything
        ? state.all ?? const <LeaveRequest>[]
        : state.inbox;
    final searched = filterLeaves(
      source.where((r) => leaveMatchesQuery(r, _query)),
      widget.inbox ? _filters : const LeaveFilters(),
    );
    final waiting = widget.inbox && _everything && state.all == null;

    return Column(
      children: [
        PageGutter(
          child: Row(
            children: [
              Expanded(
                child: AppSearchField(
                  controller: _search,
                  hint: widget.inbox
                      ? 'Сотрудник, партнёр или #номер'
                      : 'Вид отсутствия или #номер',
                  onChanged: (query) => setState(() => _query = query),
                ),
              ),
              const SizedBox(width: 8),
              if (widget.inbox)
                AppToolButton(
                  icon: Icons.tune_rounded,
                  tooltip: 'Фильтры',
                  badge: _filters.count,
                  onPressed: () => _openFilters(source),
                )
              else
                AppToolButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Новая заявка',
                  filled: true,
                  onPressed: () => showLeaveRequestForm(context),
                ),
            ],
          ),
        ),
        if (widget.inbox) ...[
          const SizedBox(height: 8),
          PageGutter(
            child: SizedBox(
              width: double.infinity,
              child: AppSegmentedControl<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('На решение')),
                  ButtonSegment(value: true, label: Text('Все заявки')),
                ],
                selected: {_everything},
                showSelectedIcon: false,
                onSelectionChanged: (value) => _setEverything(value.first),
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (_everything && state.allError != null)
          PageGutter(
            child: AppErrorBanner(
              state.allError!,
              onRetry: context.read<VacationCubit>().loadAll,
            ),
          ),
        Expanded(
          child: waiting
              ? state.allError == null
                    ? const Center(child: AppSpinner())
                    : const SizedBox.shrink()
              : _list(context, state, searched),
        ),
      ],
    );
  }

  Widget _list(
    BuildContext context,
    VacationState state,
    List<LeaveRequest> searched,
  ) {
    final cubit = context.read<VacationCubit>();
    final counts = {
      for (final f in _StatusFilter.values) f: searched.where(f.matches).length,
    };
    final visible = searched.where(_filter.matches).toList();
    final year = vacationParseYmd(state.today).year;
    final gutter = PageInsets.gutterOf(context);

    return RefreshIndicator.adaptive(
      onRefresh: widget.onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 38,
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final f in _StatusFilter.values)
                      if (f == _StatusFilter.all ||
                          f == _filter ||
                          counts[f]! > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _FilterChip(
                            label: f.label,
                            count: counts[f]!,
                            selected: f == _filter,
                            onTap: () => setState(() => _filter = f),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 10)),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              0,
              gutter,
              24 + MediaQuery.paddingOf(context).bottom,
            ),
            sliver: SliverMainAxisGroup(
              slivers: [
                if (visible.isEmpty)
                  SliverToBoxAdapter(
                    child: VacationMessage(
                      icon: widget.inbox
                          ? Icons.task_alt_rounded
                          : Icons.inbox_outlined,
                      title: _query.isNotEmpty || _filters.count > 0
                          ? 'Ничего не нашли'
                          : widget.inbox && _filter == _StatusFilter.pending
                          ? 'Все заявки рассмотрены'
                          : 'Заявок нет',
                      text:
                          widget.inbox &&
                              _filter == _StatusFilter.pending &&
                              _query.isEmpty &&
                              _filters.count == 0
                          ? 'Новые заявки на согласование появятся здесь.'
                          : null,
                    ),
                  )
                else
                  SliverList.separated(
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final r = visible[i];
                      final decide =
                          widget.inbox && canDecideLeave(r, state.viewer);
                      final busy = state.busyIds.contains(r.id);
                      return LeaveRequestCard(
                        request: r,
                        currentYear: year,
                        kinds: state.kinds,
                        showEmployee:
                            widget.inbox || !isOwnLeave(r, state.viewer),
                        onTap: () =>
                            showLeaveRequestSheet(context, requestId: r.id),
                        actions: !decide
                            ? null
                            : busy
                            ? const LinearProgressIndicator()
                            : Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Theme.of(
                                          context,
                                        ).colorScheme.error,
                                        visualDensity: VisualDensity.compact,
                                        textStyle: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      onPressed: () => decideLeave(
                                        context,
                                        cubit,
                                        r,
                                        approve: false,
                                      ),
                                      child: const Text('Отклонить'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        textStyle: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      onPressed: () => decideLeave(
                                        context,
                                        cubit,
                                        r,
                                        approve: true,
                                      ),
                                      child: const Text('Утвердить'),
                                    ),
                                  ),
                                ],
                              ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = selected ? scheme.onPrimary : scheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? scheme.primary : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Center(
              child: Text.rich(
                TextSpan(
                  text: label,
                  children: [
                    TextSpan(
                      text: '  $count',
                      style: TextStyle(color: ink.withValues(alpha: 0.65)),
                    ),
                  ],
                ),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
