import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/shell/app_nav_config.dart';
import '../domain/hub_badges.dart';
import '../model/hub_tile.dart';
import 'hub_badges_cubit.dart';

final hubBadgeKinds = {
  AppNavId.timeTracking.name: HubBadgeKind.timeTracking,
  AppNavId.expenses.name: HubBadgeKind.expenses,
  AppNavId.correspondence.name: HubBadgeKind.correspondence,
  AppNavId.vacationSchedule.name: HubBadgeKind.vacation,
  AppNavId.todo.name: HubBadgeKind.todo,
};

String hubBadgePath(HubBadgeTarget target) => switch (target) {
  HubBadgeTarget.reportReviews => AppRoutes.timeTrackingReviews,
  HubBadgeTarget.expensePayouts => AppRoutes.expensesPayouts,
  HubBadgeTarget.outgoingLetters => AppRoutes.correspondenceAttention(
    outgoing: true,
  ),
  HubBadgeTarget.incomingLetters => AppRoutes.correspondenceAttention(),
  HubBadgeTarget.leaveDecisions => AppRoutes.vacationTab('inbox'),
  HubBadgeTarget.ownLeaves => AppRoutes.vacationTab('requests'),
  HubBadgeTarget.boardInvites => AppRoutes.todoInvites,
};

String hubTilePath(BuildContext context, HubNavTile tile) {
  final badges = context.read<HubBadgesCubit?>()?.state;
  final target = badges?[hubBadgeKinds[tile.id]]?.target;
  return target == null ? tile.path : hubBadgePath(target);
}
