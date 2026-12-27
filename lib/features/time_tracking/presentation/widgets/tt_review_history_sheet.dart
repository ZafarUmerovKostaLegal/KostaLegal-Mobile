import 'package:flutter/material.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/entities/tt_review_event.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/tt_review_history.dart';
import '../tt_report_ui.dart';

Future<void> showTtReviewHistory(
  BuildContext context, {
  required TtPartnerConfirmation item,
  required TtReportsRepository reports,
  required TtPeople people,
  DateTime Function() now = DateTime.now,
}) => showAppSheet<void>(
  context: context,
  builder: (_) => _HistorySheet(item, reports, people, now),
);

class _HistorySheet extends StatefulWidget {
  const _HistorySheet(this.item, this.reports, this.people, this.now);

  final TtPartnerConfirmation item;
  final TtReportsRepository reports;
  final TtPeople people;
  final DateTime Function() now;

  @override
  State<_HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends State<_HistorySheet> {
  late Future<List<TtReviewEvent>> _events = widget.reports.listHistory(
    widget.item.id,
  );

  void _retry() => setState(() {
    _events = widget.reports.listHistory(widget.item.id);
  });

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    header: AppSheetHeader(
      icon: Icons.history_rounded,
      title: 'История проверки',
      subtitle: widget.item.displayTitle,
      onClose: () => Navigator.of(context).pop(),
    ),
    body: FutureBuilder<List<TtReviewEvent>>(
      future: _events,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const TtLoadingBlock();
        }
        if (snapshot.error case final error?) {
          return TtReportFailure(text: userErrorText(error), onRetry: _retry);
        }
        return _timeline(snapshot.data ?? const []);
      },
    ),
  );

  Widget _timeline(List<TtReviewEvent> events) {
    if (events.isEmpty) {
      return const AppEmptyState(
        icon: Icons.history_rounded,
        title: 'Событий пока нет',
      );
    }
    final summary = ttReviewSummary(events, widget.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (summary != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AppTag(
                label: summary,
                color: ttReportBlue,
                icon: Icons.schedule_rounded,
              ),
            ),
          ),
        for (final (i, event) in events.indexed)
          _row(event, i == 0 ? null : events[i - 1]),
        if (events.any((event) => event.legacy))
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: AppHint(
              'Подробная история появилась недавно: для старых отчётов видны '
              'только дата отправки и подписи партнёров.',
            ),
          ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _row(TtReviewEvent event, TtReviewEvent? previous) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 10,
          height: 10,
          margin: const EdgeInsets.only(top: 4, right: 12),
          decoration: BoxDecoration(
            color: _color(event),
            shape: BoxShape.circle,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ttReviewEventText(event, widget.people.name),
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                ),
              ),
              AppHint(
                [
                  ttMomentLabel(event.at.toIso8601String()),
                  event.actorId > 0
                      ? widget.people.name(event.actorId)
                      : 'автоматически',
                  if (previous != null)
                    'через ${ttDurationLabel(previous.at, event.at)}',
                ].join(' · '),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Color _color(TtReviewEvent event) => switch (event.kind) {
    TtReviewEventKind.signed || TtReviewEventKind.confirmed => ttReportGreen,
    TtReviewEventKind.unsigned || TtReviewEventKind.reset => ttReportRed,
    TtReviewEventKind.reopened => ttReportAmber,
    TtReviewEventKind.priority => ttPriorityColor(
      TtReviewPriority.parse(event.to),
    ),
    _ => ttReportBlue,
  };
}
