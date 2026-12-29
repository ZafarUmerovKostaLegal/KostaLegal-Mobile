import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_report_models.dart';
import '../bloc/tt_report_builder_cubit.dart';
import '../tt_report_ui.dart';

class TtReportSectionButton extends StatelessWidget {
  const TtReportSectionButton({
    super.key,
    required this.current,
    required this.pendingCount,
    required this.onSelected,
  });

  final TtReportSection current;
  final int pendingCount;
  final ValueChanged<TtReportSection> onSelected;

  Future<void> _pick(BuildContext context) async {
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
            hint: section == TtReportSection.forReview && pendingCount > 0
                ? ttPlural(pendingCount, 'отчёт', 'отчёта', 'отчётов')
                : null,
            selected: section == current,
          ),
      ],
    );
    if (next != null) onSelected(next);
  }

  @override
  Widget build(BuildContext context) => AppDropButton(
    label: current.label,
    tooltip: 'Раздел отчётов',
    badge: current == TtReportSection.forReview ? 0 : pendingCount,
    onTap: () => _pick(context),
  );
}

class TtReportToolbar extends StatefulWidget {
  const TtReportToolbar({super.key, required this.sections});

  final Widget sections;

  @override
  State<TtReportToolbar> createState() => _TtReportToolbarState();
}

class _TtReportToolbarState extends State<TtReportToolbar> {
  late final _search = TextEditingController(text: _cubit.state.search);

  TtReportBuilderCubit get _cubit => context.read();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setType(TtReportType type) {
    final filters = _cubit.state.filters;
    if (type != filters.type) _cubit.apply(filters.withType(type));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          ttReportGutter,
          4,
          ttReportGutter,
          8,
        ),
        child: Row(
          children: [
            Expanded(
              child: AppSearchField(
                controller: _search,
                hint: 'Поиск по отчёту',
                onChanged: _cubit.search,
              ),
            ),
            const SizedBox(width: 8),
            widget.sections,
          ],
        ),
      ),
      BlocSelector<TtReportBuilderCubit, TtReportBuilderState, TtReportType>(
        selector: (state) => state.filters.type,
        builder: (_, current) => TtChipStrip(
          padding: const EdgeInsets.fromLTRB(
            ttReportGutter,
            0,
            ttReportGutter,
            8,
          ),
          children: [
            for (final type in TtReportType.values)
              TtPill(
                label: type.label,
                selected: type == current,
                onTap: () => _setType(type),
              ),
          ],
        ),
      ),
    ],
  );
}
