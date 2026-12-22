import '../../features/auth/domain/entities/user.dart';
import '../../features/expenses/domain/entities/expense_sections.dart';
import '../../features/time_tracking/domain/tt_access.dart';
import '../auth/account_access.dart';
import '../shell/app_nav_config.dart';
import 'app_routes.dart';

bool _within(String location, String path) =>
    location == path || location.startsWith('$path/');

String? routeAccessRedirect(User user, String location) {
  if (location == AppRoutes.splash || location == AppRoutes.home) return null;

  AppNavItemDef? module;
  for (final item in appNavDefinitions) {
    if (navItemMatchesLocation(item, location)) {
      module = item;
      break;
    }
  }

  if (module == null) {
    return isRestrictedAccount(user.email) ? AppRoutes.home : null;
  }
  if (!canOpenModule(user, module.id)) return AppRoutes.home;

  if (module.id == AppNavId.timeTracking) {
    return _timeTrackingRedirect(user, location);
  }
  if (module.id == AppNavId.expenses) return _expensesRedirect(user, location);
  return null;
}

String? _timeTrackingRedirect(User user, String location) {
  if (location == AppRoutes.timeTracking) return null;
  final allowed =
      !isScheduleOnlyAccount(user.email) &&
      (!_within(location, AppRoutes.timeTrackingReportPreview) ||
          canViewTimeTrackingReports(user)) &&
      (!_within(location, AppRoutes.timeTrackingInvoices) ||
          canManageInvoices(user)) &&
      (!_within(location, AppRoutes.timeTrackingNewProject) ||
          canManageTimeTrackingSettings(user));
  return allowed ? null : AppRoutes.timeTracking;
}

String? _expensesRedirect(User user, String location) {
  final moderation =
      _within(location, AppRoutes.expensesRequests) ||
      _within(location, AppRoutes.expensesReport);
  if (moderation && !ExpenseAccess.canModerate(user.role, user.position)) {
    return AppRoutes.expenses;
  }
  if (_within(location, AppRoutes.expensesCash) &&
      !ExpenseAccess.canSeeCash(user.role, user.position)) {
    return AppRoutes.expenses;
  }
  return null;
}
