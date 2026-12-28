import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/utils/vacation_attendance.dart';
import '../../domain/utils/vacation_logic.dart';
import '../bloc/vacation_person_cubit.dart';
import '../vacation_ui.dart';

class PersonPassesCard extends StatefulWidget {
  const PersonPassesCard({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final VacationPersonState state;
  final VoidCallback onRetry;

  @override
  State<PersonPassesCard> createState() => _PersonPassesCardState();
}

class _PersonPassesCardState extends State<PersonPassesCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    if (state.card?.person.authUserId == null) {
      return const AppHint(
        'Привяжите пользователя системы — появятся опоздания и дни без '
        'прохода.',
      );
    }
    if (state.passesError case final error?) {
      return AppErrorBanner(error, onRetry: widget.onRetry);
    }
    final passes = state.passes;
    if (passes == null) {
      return const VacationCard(
        child: Row(
          children: [
            SizedBox.square(dimension: 20, child: AppSpinner(strokeWidth: 2)),
            SizedBox(width: 12),
            Expanded(child: Text('Загружаем отметки проходов…')),
          ],
        ),
      );
    }
    final planned = {
      for (final day in state.card!.days)
        day.date: absenceKeyLabel(absenceKeyOf(day.kind, day.kindCode)),
    };
    final onLeave = passes.days
        .where((day) => !day.late && planned.containsKey(day.date))
        .length;
    final average = passes.averageLate;
    final workday = passes.workday;
    return VacationCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Figure(
            icon: Icons.schedule_rounded,
            color: vacationLateColor,
            label: 'Опоздания',
            value: '${passes.lateCount}',
            hint: passes.lateCount == 0
                ? null
                : 'Всего ${lateDuration(passes.lateMinutes)}'
                      ' · в среднем ${lateDuration(average ?? 0)}',
          ),
          const SizedBox(height: 10),
          _Figure(
            icon: Icons.person_off_outlined,
            color: toneColor(LeaveTone.negative),
            label: 'Без прохода',
            value: daysWord(passes.missedCount),
            hint: onLeave == 0
                ? null
                : 'Из них по графику отсутствий: ${daysWord(onLeave)}',
          ),
          const SizedBox(height: 8),
          AppHint(
            'Норма прихода: ${workday.startTime}'
            '${workday.lateMinutes > 0 ? ' (+${workday.lateMinutes} мин)' : ''}'
            '. Выходные не считаются.',
          ),
          if (passes.days.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _open = !_open),
                icon: AppIcon(
                  _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                ),
                label: Text(
                  _open ? 'Скрыть дни' : 'Показать дни (${passes.days.length})',
                ),
              ),
            ),
          if (_open)
            for (final day in passes.days)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${formatVacationDate(day.date, withYear: false)} · '
                      '${_title(day)}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (day.arrival != null) AppHint('Приход ${day.arrival}'),
                    if (!day.late && planned[day.date] != null)
                      AppHint('По графику: ${planned[day.date]}'),
                    if (day.explanation != null) AppHint(day.explanation!),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  static String _title(PassDay day) => !day.late
      ? 'без прохода'
      : day.minutes == null
      ? 'опоздание'
      : 'опоздание ${lateDuration(day.minutes!)}';
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.hint,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppIcon(icon, size: 20, color: context.readableInk(color)),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(label), if (hint != null) AppHint(hint!)],
        ),
      ),
      const SizedBox(width: 8),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
    ],
  );
}
