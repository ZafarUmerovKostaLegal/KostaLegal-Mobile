import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_report_filters.dart';
import '../../domain/entities/tt_report_models.dart';
import '../bloc/tt_report_builder_cubit.dart';
import '../tt_report_ui.dart';

class TtReportToolbar extends StatefulWidget {
  const TtReportToolbar({
    super.key,
    required this.pendingCount,
    required this.onSection,
  });

  final int pendingCount;
  final ValueChanged<TtReportSection> onSection;

  @override
  State<TtReportToolbar> createState() => _TtReportToolbarState();
}

class _TtReportToolbarState extends State<TtReportToolbar> {
  late final _search = TextEditingController(text: _cubit.state.search);
  late bool _searching = _search.text.isNotEmpty;

  TtReportBuilderCubit get _cubit => context.read();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _closeSearch() {
    _search.clear();
    _cubit.search('');
    setState(() => _searching = false);
  }

  Future<void> _pickSection(TtReportSection current) async {
    final next = await showAppActionSheet<TtReportSection>(
      context: context,
      icon: Icons.insert_chart_outlined_rounded,
      caption: 'Отчёты',
      title: 'Раздел',
      actions: [
        for (final section in TtReportSection.values)
          AppSheetActionItem(
            value: section,
            icon: switch (section) {
              TtReportSection.build => Icons.tune_rounded,
              TtReportSection.weekly => Icons.view_week_outlined,
              TtReportSection.monthly => Icons.calendar_month_outlined,
              TtReportSection.partnerConfirmed => Icons.verified_outlined,
              TtReportSection.forReview => Icons.draw_outlined,
            },
            label: section.label,
            hint:
                section == TtReportSection.forReview && widget.pendingCount > 0
                ? ttPlural(widget.pendingCount, 'отчёт', 'отчёта', 'отчётов')
                : null,
            selected: section == current,
          ),
      ],
    );
    if (next != null && mounted) widget.onSection(next);
  }

  Future<void> _pickType(TtReportType current) async {
    final next = await showAppActionSheet<TtReportType>(
      context: context,
      icon: Icons.category_outlined,
      caption: 'Отчёты',
      title: 'Тип отчёта',
      actions: [
        for (final type in TtReportType.values)
          AppSheetActionItem(
            value: type,
            icon: switch (type) {
              TtReportType.time => Icons.schedule_rounded,
              TtReportType.expenses => Icons.receipt_long_outlined,
              TtReportType.uninvoiced => Icons.pending_actions_rounded,
              TtReportType.projectBudget =>
                Icons.account_balance_wallet_outlined,
            },
            label: type.label,
            selected: type == current,
          ),
      ],
    );
    if (next == null || next == current || !mounted) return;
    await _cubit.apply(_cubit.state.filters.withType(next));
  }

  @override
  Widget build(BuildContext context) =>
      BlocSelector<TtReportBuilderCubit, TtReportBuilderState, TtReportFilters>(
        selector: (state) => state.filters,
        builder: (context, filters) => Padding(
          padding: const EdgeInsets.fromLTRB(
            ttReportGutter,
            4,
            ttReportGutter,
            8,
          ),
          child: _searching && filters.section.isBuilder
              ? _searchRow()
              : _mainRow(filters),
        ),
      );

  Widget _searchRow() => Row(
    children: [
      Expanded(
        child: AppSearchField(
          controller: _search,
          hint: 'Поиск по отчёту',
          autofocus: _search.text.isEmpty,
          onChanged: _cubit.search,
        ),
      ),
      const SizedBox(width: 8),
      AppToolButton(
        icon: Icons.close_rounded,
        tooltip: 'Закрыть поиск',
        onPressed: _closeSearch,
      ),
    ],
  );

  Widget _mainRow(TtReportFilters filters) {
    final TtReportFilters(:section, :type) = filters;
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                flex: section.label.length + 6,
                child: _DropButton(
                  label: section.label,
                  tooltip: 'Раздел отчётов',
                  filled: true,
                  badge: section == TtReportSection.forReview
                      ? 0
                      : widget.pendingCount,
                  onTap: () => _pickSection(section),
                ),
              ),
              if (section.isBuilder) ...[
                const SizedBox(width: 8),
                Flexible(
                  flex: type.label.length + 6,
                  child: _DropButton(
                    label: type.label,
                    tooltip: 'Тип отчёта',
                    onTap: () => _pickType(type),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (section.isBuilder) ...[
          const SizedBox(width: 8),
          AppToolButton(
            icon: Icons.search_rounded,
            tooltip: 'Поиск',
            onPressed: () => setState(() => _searching = true),
          ),
        ],
      ],
    );
  }
}

class _DropButton extends StatelessWidget {
  const _DropButton({
    required this.label,
    required this.tooltip,
    required this.onTap,
    this.filled = false,
    this.badge = 0,
  });

  final String label;
  final String tooltip;
  final VoidCallback onTap;
  final bool filled;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = filled ? scheme.onPrimary : scheme.onSurface;
    return Tooltip(
      message: tooltip,
      child: Badge(
        isLabelVisible: badge > 0,
        label: Text('$badge'),
        offset: const Offset(2, -4),
        child: Material(
          color: filled ? scheme.primary : scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: filled
                ? BorderSide.none
                : BorderSide(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 44,
              child: Padding(
                padding: const EdgeInsets.only(left: 12, right: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                      ),
                    ),
                    AppIcon(
                      Icons.arrow_drop_down_rounded,
                      size: 20,
                      color: ink,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
