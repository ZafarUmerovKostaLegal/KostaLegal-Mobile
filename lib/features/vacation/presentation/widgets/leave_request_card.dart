import 'package:flutter/material.dart';

import '../../domain/entities/vacation_models.dart';
import '../../domain/utils/vacation_logic.dart';
import '../vacation_ui.dart';

class LeaveRequestCard extends StatelessWidget {
  const LeaveRequestCard({
    super.key,
    required this.request,
    required this.currentYear,
    this.showEmployee = false,
    this.kinds,
    this.onTap,
    this.actions,
  });

  final LeaveRequest request;
  final int currentYear;
  final bool showEmployee;
  final List<LeaveKind>? kinds;
  final VoidCallback? onTap;

  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final r = request;
    final key = absenceKeyOf(r.kind, r.kindCode);
    final kindLabel = leaveKindLabel(r.kind, r.kindCode, kinds);
    final waiting = leaveWaitingFor(r);
    final muted = TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5);

    return VacationCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AbsenceKindBadge(kindKey: key, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showEmployee) ...[
                      Text(
                        r.employeeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        kindLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted,
                      ),
                    ] else
                      Text(
                        kindLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: formatVacationRange(
                              r.dateFrom,
                              r.dateTo,
                              currentYear: currentYear,
                            ),
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextSpan(text: '  ·  ${daysWord(r.daysCount)}'),
                        ],
                      ),
                      style: muted.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text('#${r.id}', style: muted.copyWith(fontSize: 11.5)),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LeaveStatusPill(request: r, dense: true),
              if (waiting != null)
                Text(
                  waiting,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted.copyWith(fontSize: 12),
                ),
            ],
          ),
          if (actions != null) ...[const SizedBox(height: 10), actions!],
        ],
      ),
    );
  }
}
