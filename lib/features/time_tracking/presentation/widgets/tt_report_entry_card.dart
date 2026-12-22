import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../domain/entities/tt_report_entry.dart';
import '../../domain/tt_report_period.dart';
import '../tt_report_ui.dart';

class TtReportEntryCard extends StatelessWidget {
  const TtReportEntryCard({
    super.key,
    required this.entry,
    required this.people,
    this.detailed = false,
    this.duplicate = false,
    this.showEmployee = true,
    this.scopeName = '',
    this.onTap,
  });

  final TtReportEntry entry;
  final TtPeople people;
  final bool detailed;
  final bool duplicate;
  final bool showEmployee;
  final String scopeName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(
      fontSize: 12.5,
      height: 1.35,
      fontWeight: FontWeight.w500,
      color: scheme.onSurfaceVariant,
    );
    final title = entry.taskName.isNotEmpty
        ? entry.taskName
        : entry.projectName.isNotEmpty
        ? entry.projectName
        : 'Без задачи';
    final place = [
      if (detailed || entry.taskName.isNotEmpty) entry.projectName,
      if (detailed) entry.clientName,
    ].where((s) => s.isNotEmpty && s != title).join(' · ');
    final strike = entry.isVoided ? TextDecoration.lineThrough : null;
    final hours = entry.isBillable && entry.billableHours > 0
        ? entry.billableHours
        : entry.hours;
    final tags = <Widget>[
      if (entry.isVoided)
        AppTag(
          label: entry.isReallocated ? 'Перенесена' : 'Снята с учёта',
          color: ttReportRed,
        ),
      if (duplicate) const AppTag(label: 'Дубль', color: ttReportAmber),
      if (!entry.isBillable)
        const AppTag(label: 'Не оплачивается', color: Color(0xFF64748B)),
      if (entry.isPaid)
        const AppTag(label: 'Оплачена', color: ttReportGreen)
      else if (entry.isInvoiced)
        const AppTag(label: 'В счёте', color: ttReportBlue),
      if (scopeName.isNotEmpty)
        AppTag(label: scopeName, color: const Color(0xFF64748B)),
    ];
    return TtReportSurface(
      onTap: onTap,
      accent: ttScopeColor(entry.scopeColor),
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showEmployee) ...[
                people.avatar(entry.authUserId, size: 32),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: detailed ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        decoration: strike,
                        color: scheme.onSurface,
                      ),
                    ),
                    if (showEmployee) Text(entry.employeeName, style: muted),
                    if (place.isNotEmpty)
                      Text(
                        place,
                        maxLines: detailed ? 3 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    ttFormatHours(hours),
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      decoration: strike,
                      color: scheme.onSurface,
                    ),
                  ),
                  if (entry.amount > 0 && entry.isBillable)
                    Text(
                      ttFormatMoney(entry.amount, entry.currency),
                      style: muted,
                    ),
                ],
              ),
            ],
          ),
          if (entry.note.isNotEmpty) ...[
            const SizedBox(height: 7),
            Text(
              entry.note,
              maxLines: detailed ? 12 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: scheme.onSurface.withValues(alpha: 0.85),
              ),
            ),
          ],
          if (detailed && entry.rate > 0) ...[
            const SizedBox(height: 6),
            Text(
              'Ставка ${ttFormatMoney(entry.rate, entry.currency)} за час'
              '${entry.hours == hours ? '' : ' · отработано ${ttFormatHours(entry.hours)}'}',
              style: muted,
            ),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: tags),
          ],
        ],
      ),
    );
  }
}
