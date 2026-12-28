import 'package:equatable/equatable.dart';

import '../../auth/domain/entities/user.dart';

enum HubBadgeKind { timeTracking, expenses, correspondence, vacation, todo }

enum HubBadgeTarget {
  reportReviews,
  expensePayouts,
  outgoingLetters,
  incomingLetters,
  leaveDecisions,
  ownLeaves,
  boardInvites,
}

class HubBadge extends Equatable {
  const HubBadge({
    this.count = 0,
    this.label = '',
    this.info = 0,
    this.infoLabel = '',
    this.target,
  });

  final int count;
  final String label;
  final int info;
  final String infoLabel;
  final HubBadgeTarget? target;

  bool get isEmpty => count <= 0 && info <= 0;

  @override
  List<Object?> get props => [count, label, info, infoLabel, target];
}

String hubBadgeText(int count) => count > 99 ? '99+' : '$count';

HubBadge reviewsBadge(int count) => HubBadge(
  count: count,
  label: '$count отчётов ожидают вашей подписи',
  target: count > 0 ? HubBadgeTarget.reportReviews : null,
);

HubBadge expensesBadge({
  required bool confirmer,
  required int payouts,
  required int approvals,
}) {
  final approvalsLabel = '$approvals заявок на согласование расходов';
  if (!confirmer) return HubBadge(count: approvals, label: approvalsLabel);
  return HubBadge(
    count: payouts,
    label: '$payouts расходов ждут подтверждения возмещения',
    info: approvals,
    infoLabel: approvalsLabel,
    target: payouts > 0 ? HubBadgeTarget.expensePayouts : null,
  );
}

HubBadge lettersBadge({required int outgoing, required int incoming}) {
  final total = outgoing + incoming;
  return HubBadge(
    count: total,
    label: '$total писем требуют вашего внимания',
    target: outgoing > 0
        ? HubBadgeTarget.outgoingLetters
        : incoming > 0
        ? HubBadgeTarget.incomingLetters
        : null,
  );
}

HubBadge leavesBadge({required int toDecide, required int mine}) => toDecide > 0
    ? HubBadge(
        count: toDecide,
        label: '$toDecide заявок на отпуск ждут вашего согласования',
        target: HubBadgeTarget.leaveDecisions,
      )
    : HubBadge(
        count: mine,
        label: '$mine ваших заявок на рассмотрении',
        target: mine > 0 ? HubBadgeTarget.ownLeaves : null,
      );

HubBadge invitesBadge(int count) => HubBadge(
  count: count,
  label: '$count приглашений на доски',
  target: count > 0 ? HubBadgeTarget.boardInvites : null,
);

abstract interface class HubBadgesRepository {
  Set<HubBadgeKind> kindsFor(User user);

  Future<HubBadge> load(HubBadgeKind kind, User user);
}
