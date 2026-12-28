import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../admin/presentation/admin_ui.dart';
import '../../../vacation/domain/utils/vacation_logic.dart';
import '../../../vacation/presentation/vacation_ui.dart';
import '../../domain/hr_logic.dart';
import '../../domain/hr_models.dart';
import '../bloc/hr_card_cubit.dart';

class HrLeaveTab extends StatelessWidget {
  const HrLeaveTab({
    super.key,
    required this.state,
    required this.year,
    required this.onOpenSchedule,
  });

  final HrCardState state;
  final int year;
  final VoidCallback onOpenSchedule;

  @override
  Widget build(BuildContext context) {
    final employee = state.employee;
    final spans = absenceSpans(state.absences);
    final error =
        state.errors[HrPart.schedule] ?? state.errors[HrPart.absences];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionTitle('График $year'),
        if (employee != null && employee.note.isNotEmpty) ...[
          AppHint(employee.note),
          const SizedBox(height: 10),
        ],
        if (error != null)
          AppErrorBanner(error, onRetry: context.read<HrCardCubit>().load)
        else if (employee == null)
          AppHint(
            'Сотрудника нет в графике отпусков $year. Он появится, когда вы '
            'откроете «График отпусков» → «Сотрудники графика».',
          )
        else if (spans.isEmpty)
          const AppHint('Отмеченных отсутствий за год пока нет'),
        for (final span in spans)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Span(span),
          ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: onOpenSchedule,
          icon: const AppIcon(Icons.calendar_month_outlined, size: 18),
          label: const Text('Открыть график отпусков'),
        ),
      ],
    );
  }
}

class _Span extends StatelessWidget {
  const _Span(this.span);

  final AbsenceSpan span;

  @override
  Widget build(BuildContext context) {
    final key = absenceKeyOf(span.kind, span.kindCode);
    final color = context.readableInk(absenceColor(key));
    return AdminCard(
      child: Row(
        children: [
          AppIcon(absenceIcon(key), size: 22, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatVacationRange(span.from, span.to),
                  style: adminTitleStyle(context),
                ),
                const SizedBox(height: 2),
                Text(
                  '${leaveKindLabel(span.kind, span.kindCode)} · '
                  '${daysWord(span.days)}',
                  style: adminNoteStyle(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
