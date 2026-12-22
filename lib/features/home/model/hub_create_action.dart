import '../../../core/auth/org_roles.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/shell/app_nav_config.dart';
import '../../auth/domain/entities/user.dart';

enum HubCreateAction {
  timeEntry(AppNavId.timeTracking, AppRoutes.timeTracking),
  expense(AppNavId.expenses, AppRoutes.expenses),
  ticket(AppNavId.tickets, AppRoutes.tickets),
  vacation(AppNavId.vacationSchedule, AppRoutes.vacationSchedule);

  const HubCreateAction(this.module, this.path);

  final AppNavId module;
  final String path;

  String get location => AppRoutes.withCreate(path);
}

List<HubCreateAction> availableCreateActions(User? user) {
  if (user == null) return const [];
  final modules = getVisibleAppNavItems(user).map((item) => item.id).toSet();
  return [
    for (final action in HubCreateAction.values)
      if (modules.contains(action.module) &&
          (action != HubCreateAction.ticket || !isItOrgRole(user.role)))
        action,
  ];
}
