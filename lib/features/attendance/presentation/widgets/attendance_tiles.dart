import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../domain/entities/attendance_row.dart';
import '../../domain/entities/attendance_status.dart';
import '../../domain/utils/attendance_logic.dart';
import '../attendance_ui.dart';

class AttendanceRowTile extends StatelessWidget {
  const AttendanceRowTile({
    super.key,
    required this.row,
    required this.now,
    required this.onTap,
  });

  final AttendanceRow row;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = statusOf(row);
    final worked = workedTime(row, now);
    final absent = status == AttendanceStatus.absent;

    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              _StatusAvatar(name: row.name, status: status),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            row.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (row.hasExplanation) ...[
                          const SizedBox(width: 4),
                          Tooltip(
                            message: 'Есть объяснительная',
                            child: AppIcon(
                              Icons.description_outlined,
                              size: 15,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                        if (!row.isMapped) ...[
                          const SizedBox(width: 4),
                          Tooltip(
                            message: 'Не привязан к учётной записи',
                            child: AppIcon(
                              Icons.link_off_rounded,
                              size: 15,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (row.department.isNotEmpty)
                      Text(
                        row.department,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (absent)
                _Tag(text: status.personLabel, color: status.color)
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: formatAttendanceTime(row.firstTime),
                            style: TextStyle(
                              color: status == AttendanceStatus.late
                                  ? status.color
                                  : null,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextSpan(
                            text: ' → ',
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                          TextSpan(
                            text: worked.ongoing || worked.noExit
                                ? '…'
                                : formatAttendanceTime(row.lastTime),
                          ),
                        ],
                      ),
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    _WorkedLabel(worked: worked),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkedLabel extends StatelessWidget {
  const _WorkedLabel({required this.worked});

  final WorkedTime worked;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (worked.noExit) {
      return Text(
        'нет выхода',
        style: TextStyle(fontSize: 12, color: AttendanceStatus.late.color),
      );
    }
    if (worked.ongoing) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: AttendanceStatus.presentOnTime.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            'в офисе · ${formatWorked(worked.duration)}',
            style: TextStyle(
              fontSize: 12,
              color: AttendanceStatus.presentOnTime.color,
            ),
          ),
        ],
      );
    }
    return Text(
      '${formatWorked(worked.duration)} ч',
      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
    );
  }
}

class AttendanceSummaryTile extends StatelessWidget {
  const AttendanceSummaryTile({
    super.key,
    required this.summary,
    required this.onTap,
  });

  final EmployeePeriodSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = summary;
    final worst = s.absent > 0
        ? AttendanceStatus.absent
        : s.late > 0
        ? AttendanceStatus.late
        : AttendanceStatus.presentOnTime;
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _StatusAvatar(name: s.name, status: worst),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (s.subtitle.isNotEmpty)
                          Text(
                            s.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${formatWorked(s.worked)} ч',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      Tooltip(
                        message: 'Средний приход – уход',
                        child: Text(
                          '${formatMinuteOfDay(s.avgArrival)}–'
                          '${formatMinuteOfDay(s.avgDeparture)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  AppIcon(
                    Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 5,
                runSpacing: 6,
                children: [
                  _Tag(
                    text: '${s.present}/${s.days} дн.',
                    color: scheme.onSurfaceVariant,
                    icon: Icons.event_available_outlined,
                  ),
                  if (s.late > 0)
                    _Tag(
                      text: '${s.late} опозд.',
                      color: AttendanceStatus.late.color,
                    ),
                  if (s.absent > 0)
                    _Tag(
                      text: '${s.absent} пропуск.',
                      color: AttendanceStatus.absent.color,
                    ),
                  if (s.noExit > 0)
                    _Tag(
                      text: '${s.noExit} без выхода',
                      color: scheme.onSurfaceVariant,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AttendanceDayHeader extends StatelessWidget {
  const AttendanceDayHeader({
    super.key,
    required this.day,
    required this.late,
    required this.absent,
  });

  final String day;
  final int late;
  final int absent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
      child: Row(
        children: [
          Text(
            formatDayGroup(day),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: isWeekendYmd(day) ? scheme.onSurfaceVariant : null,
            ),
          ),
          const Spacer(),
          if (late > 0) _Dot(count: late, color: AttendanceStatus.late.color),
          if (absent > 0)
            _Dot(count: absent, color: AttendanceStatus.absent.color),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.count, required this.color});

  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text('$count', style: TextStyle(fontSize: 12, color: color)),
        ],
      ),
    );
  }
}

class _StatusAvatar extends StatelessWidget {
  const _StatusAvatar({required this.name, required this.status});

  final String name;
  final AttendanceStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: softOf(context, status.color),
        shape: BoxShape.circle,
        border: Border.all(color: status.color, width: 2),
      ),
      child: Text(
        initialsOf(name),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: status.color,
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tag = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: softOf(context, color),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            AppIcon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
    return tag;
  }
}
