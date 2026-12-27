import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/tt_report_logic.dart';
import '../tt_report_ui.dart';

class TtConfirmationCard extends StatelessWidget {
  const TtConfirmationCard({
    super.key,
    required this.item,
    required this.people,
    required this.stage,
    required this.busy,
    required this.onOpen,
    required this.onMenu,
    required this.onComments,
    required this.onPartners,
    this.onPriority,
    this.onSign,
  });

  final TtPartnerConfirmation item;
  final TtPeople people;
  final TtReviewStage stage;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onMenu;
  final VoidCallback onComments;
  final VoidCallback onPartners;
  final VoidCallback? onPriority;
  final VoidCallback? onSign;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(
      fontSize: 12.5,
      height: 1.35,
      fontWeight: FontWeight.w500,
      color: scheme.onSurfaceVariant,
    );
    final confirmed = item.isFullyConfirmed;
    return TtReportSurface(
      onTap: onOpen,
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.displayTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    if (item.clientName.isNotEmpty)
                      Text(item.clientName, style: muted),
                    Text(
                      ttPeriodLabel(item.dateFrom, item.dateTo),
                      style: muted,
                    ),
                  ],
                ),
              ),
              busy
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: SizedBox.square(
                        dimension: 20,
                        child: AppSpinner(strokeWidth: 2),
                      ),
                    )
                  : IconButton(
                      onPressed: onMenu,
                      tooltip: 'Действия',
                      icon: AppIcon(
                        Icons.more_vert_rounded,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (!confirmed && onPriority != null)
                GestureDetector(
                  onTap: busy ? null : onPriority,
                  child: AppTag(
                    label: item.priority.label,
                    color: ttPriorityColor(item.priority),
                    dot: true,
                  ),
                )
              else if (!confirmed)
                AppTag(
                  label: item.priority.label,
                  color: ttPriorityColor(item.priority),
                  dot: true,
                ),
              AppTag(
                label: ttReviewStageLabel(stage),
                color: ttStageColor(stage),
              ),
              if (item.isEmpty)
                const AppTag(label: 'Записей нет', color: Color(0xFF64748B)),
              if (item.invoiceId.isNotEmpty)
                AppTag(
                  label: confirmed ? 'В счёте' : 'Счёт без подписи',
                  color: confirmed ? ttReportBlue : ttReportRed,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: item.partnerIds.isEmpty
                      ? Text('Партнёры не назначены', style: muted)
                      : InkWell(
                          onTap: onPartners,
                          borderRadius: BorderRadius.circular(20),
                          child: _Signers(item: item, people: people),
                        ),
                ),
              ),
              TextButton.icon(
                onPressed: onComments,
                style: TextButton.styleFrom(
                  foregroundColor: scheme.onSurfaceVariant,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(44, 40),
                ),
                icon: const AppIcon(
                  Icons.chat_bubble_outline_rounded,
                  size: 17,
                ),
                label: Text('${item.commentsCount}'),
              ),
              if (onSign != null) ...[
                const SizedBox(width: 4),
                FilledButton(
                  onPressed: busy ? null : onSign,
                  style: appButtonStyle.merge(
                    FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                  ),
                  child: const Text('Подписать'),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
          if (item.lastComment case final comment?)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 8, bottom: 2),
              child: Text(
                '${people.name(comment.authorId)}: ${comment.text}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: muted,
              ),
            ),
        ],
      ),
    );
  }
}

class _Signers extends StatelessWidget {
  const _Signers({required this.item, required this.people});

  final TtPartnerConfirmation item;
  final TtPeople people;

  static const _shown = 4;

  @override
  Widget build(BuildContext context) {
    final ids = item.partnerIds;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final id in ids.take(_shown))
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: TtSignerAvatar(
              id: id,
              people: people,
              signed: item.signatureOf(id) != null,
            ),
          ),
        const SizedBox(width: 2),
        Text(
          '${item.signatures.length}/${ids.length}',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 6),
      ],
    );
  }
}

class TtSignerAvatar extends StatelessWidget {
  const TtSignerAvatar({
    super.key,
    required this.id,
    required this.people,
    required this.signed,
    this.size = 30,
  });

  final int id;
  final TtPeople people;
  final bool signed;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${people.name(id)}: ${signed ? 'подписал' : 'ожидает подписи'}',
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        people.avatar(id, size: size),
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              shape: BoxShape.circle,
            ),
            child: AppIcon(
              signed ? Icons.check_circle_rounded : Icons.schedule_rounded,
              size: size * 0.45,
              color: signed ? ttReportGreen : ttReportAmber,
            ),
          ),
        ),
      ],
    ),
  );
}
