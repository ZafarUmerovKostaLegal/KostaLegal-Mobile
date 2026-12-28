import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../domain/utils/vacation_dates.dart';
import '../../domain/utils/vacation_logic.dart';
import '../../domain/utils/year_calendar.dart';
import '../vacation_ui.dart';

const _weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

Color peerLoadColor(ColorScheme scheme, int load) => Color.alphaBlend(
  toneColor(
    LeaveTone.pending,
  ).withValues(alpha: const [0.0, 0.18, 0.34, 0.52, 0.72][load.clamp(0, 4)]),
  scheme.surface,
);

Color _inkOn(Color color) =>
    color.computeLuminance() > 0.24 ? const Color(0xFF1E293B) : Colors.white;

List<String?> _monthDays(int year, int month) {
  final first = DateTime(year, month);
  final count = DateTime(year, month + 1, 0).day;
  return [
    for (var i = 1; i < first.weekday; i++) null,
    for (var day = 1; day <= count; day++)
      vacationYmd(DateTime(year, month, day)),
  ];
}

class YearOverview extends StatelessWidget {
  const YearOverview({
    super.key,
    required this.year,
    required this.month,
    required this.marks,
    required this.peers,
    required this.onMonth,
  });

  final int year;
  final int month;
  final Map<String, OwnMark> marks;
  final PeerDays peers;
  final ValueChanged<int> onMonth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 720
          ? 6
          : constraints.maxWidth >= 480
          ? 4
          : 3;
      final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 1; i <= 12; i++)
            SizedBox(width: width.floorToDouble(), child: _tile(context, i)),
        ],
      );
    },
  );

  Widget _tile(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    final days = _monthDays(year, index);
    final count = days.where(marks.containsKey).length;
    final selected = index == month;
    return Semantics(
      button: true,
      selected: selected,
      container: true,
      label: [
        ruMonths[index - 1],
        if (count > 0) 'отмечено ${daysWord(count)}',
      ].join(', '),
      excludeSemantics: true,
      onTap: () => onMonth(index),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onMonth(index),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ruMonths[index - 1],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? scheme.primary : scheme.onSurface,
                        ),
                      ),
                    ),
                    if (count > 0)
                      Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                AspectRatio(
                  aspectRatio: 7 / 6,
                  child: CustomPaint(
                    painter: _MiniMonth([
                      for (final day in days)
                        if (day == null)
                          null
                        else if (marks[day] case final mark?)
                          (color: absenceColor(mark.kind), full: true)
                        else
                          (
                            color: peers[day] == null
                                ? scheme.surfaceContainerHighest
                                : peerLoadColor(
                                    scheme,
                                    peerLoad(peers[day]!.length),
                                  ),
                            full: false,
                          ),
                    ]),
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

class _MiniMonth extends CustomPainter {
  const _MiniMonth(this.cells);

  final List<({Color color, bool full})?> cells;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / 7;
    for (final (index, cell) in cells.indexed) {
      if (cell == null) continue;
      final rect = Rect.fromLTWH(
        index % 7 * step,
        index ~/ 7 * step,
        step,
        step,
      ).deflate(cell.full ? 0.75 : 1.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(step * 0.22)),
        Paint()..color = cell.color,
      );
    }
  }

  @override
  bool shouldRepaint(_MiniMonth old) => old.cells != cells;
}

class MonthBoard extends StatelessWidget {
  const MonthBoard({
    super.key,
    required this.year,
    required this.month,
    required this.marks,
    required this.peers,
    required this.selected,
    required this.onDay,
    required this.onMonth,
  });

  final int year;
  final int month;
  final Map<String, OwnMark> marks;
  final PeerDays peers;
  final String? selected;
  final ValueChanged<String> onDay;
  final ValueChanged<int> onMonth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final days = _monthDays(year, month);
    final rows = (days.length / 7).ceil();
    return VacationCard(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
      child: Column(
        children: [
          Row(
            children: [
              AppToolButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Предыдущий месяц',
                onPressed: () => onMonth(month - 1),
              ),
              Expanded(
                child: Text(
                  ruMonths[month - 1],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AppToolButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Следующий месяц',
                onPressed: () => onMonth(month + 1),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final name in _weekdays)
                Expanded(
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var row = 0; row < rows; row++)
            Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: switch (days.elementAtOrNull(row * 7 + column)) {
                      final day? => _day(context, day),
                      null => const SizedBox(height: 46),
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _day(BuildContext context, String day) {
    final scheme = Theme.of(context).colorScheme;
    final mark = marks[day];
    final away = peers[day] ?? const <PeerDay>[];
    final today = vacationYmd(DateTime.now()) == day;
    final chosen = selected == day;
    final color = mark != null
        ? absenceColor(mark.kind)
        : away.isEmpty
        ? null
        : peerLoadColor(scheme, peerLoad(away.length));
    final ink = color != null
        ? _inkOn(color)
        : isWeekendDay(day)
        ? scheme.error
        : scheme.onSurface;
    return Semantics(
      button: true,
      selected: chosen,
      container: true,
      label: [
        formatVacationDate(day),
        if (mark != null)
          '${absenceKeyLabel(mark.kind)}${mark.inRequest ? ', заявка' : ''}',
        if (away.isNotEmpty)
          'нет на месте: ${away.map((peer) => peer.name).join(', ')}',
      ].join(', '),
      excludeSemantics: true,
      onTap: () => onDay(day),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: color ?? Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: chosen
                ? BorderSide(color: scheme.onSurface, width: 2)
                : today
                ? BorderSide(color: scheme.primary, width: 1.5)
                : BorderSide.none,
          ),
          child: InkWell(
            key: ValueKey('year-day-$day'),
            borderRadius: BorderRadius.circular(10),
            onTap: () => onDay(day),
            child: SizedBox(
              height: 42,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${vacationParseYmd(day).day}',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: mark == null && !today
                            ? FontWeight.w500
                            : FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    if (away.isNotEmpty)
                      Text(
                        mark == null ? '${away.length}' : '+${away.length}',
                        style: TextStyle(
                          fontSize: 10.5,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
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
