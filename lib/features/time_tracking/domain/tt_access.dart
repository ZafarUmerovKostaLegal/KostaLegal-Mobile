import '../../../core/auth/account_access.dart';
import '../../../core/auth/org_roles.dart';
import '../../auth/domain/entities/user.dart';

enum TimeTrackingTab {
  timesheet,
  expenses,
  reports,
  statistics,
  invoices,
  clients,
  projects,
  users,
  settings,
}

const kTimeTrackingLimitedTabs = [
  TimeTrackingTab.timesheet,
  TimeTrackingTab.expenses,
];

const kTimeTrackingAllTabs = TimeTrackingTab.values;

bool hasFullTimeTrackingTabs(User? user) {
  if (isScheduleOnlyAccount(user?.email)) return false;
  final tt = (user?.timeTrackingRole ?? '').trim().toLowerCase();
  return tt == 'manager';
}

bool canManageTimeManagerClients(String? role, [String? position]) {
  final k = normalizeOrgRoleKey(role);
  if (k.isEmpty) return false;
  return k == 'администратор' || hasPartnerAccess(role, position);
}

const _invoicePositions = {
  'business development manager',
  'contracts and bd assistant',
  'accountant',
};

bool canManageInvoices(User? user) {
  if (user == null || isScheduleOnlyAccount(user.email)) return false;
  final position = (user.position ?? '').trim().toLowerCase();
  return _invoicePositions.contains(position) ||
      normalizeOrgRoleKey(user.role) == 'администратор' ||
      hasPartnerAccess(user.role, user.position);
}

bool canManageTimeTrackingSettings(User? user) {
  if (user == null) return false;
  if (user.permissions['time_tracking_can_manage_org_users'] == true) {
    return true;
  }
  return canManageTimeManagerClients(user.role, user.position);
}

bool canViewTimeTrackingReports(User? user) {
  if (user == null) return false;
  return user.permissions['time_tracking_can_view_reports'] != false;
}

bool canOverrideWeeklyLock(User? user) {
  if (user == null) return false;
  if ((user.timeTrackingRole ?? '').toLowerCase() == 'manager') return true;
  if (canManageTimeManagerClients(user.role, user.position)) return true;
  if (user.permissions['time_tracking_can_manage_time_entries_scope'] == true) {
    return true;
  }
  return false;
}

bool canGrantEditUnlock(User? viewer, int targetId) =>
    viewer != null &&
    canOverrideWeeklyLock(viewer) &&
    (viewer.id != targetId ||
        canManageTimeManagerClients(viewer.role, viewer.position));

List<TimeTrackingTab> getVisibleTimeTrackingTabs(User? user) {
  if (user == null) return const [];
  if (isScheduleOnlyAccount(user.email)) {
    return const [TimeTrackingTab.timesheet];
  }
  final tt = (user.timeTrackingRole ?? '').trim().toLowerCase();
  if (tt != 'manager' && tt != 'user') return const [];
  if (hasFullTimeTrackingTabs(user)) {
    final all = [...kTimeTrackingAllTabs];
    if (!canViewTimeTrackingReports(user)) {
      all
        ..remove(TimeTrackingTab.reports)
        ..remove(TimeTrackingTab.statistics);
    }
    if (!canManageInvoices(user)) all.remove(TimeTrackingTab.invoices);
    return all;
  }
  return [...kTimeTrackingLimitedTabs];
}

String timeTrackingTabLabel(TimeTrackingTab tab) {
  switch (tab) {
    case TimeTrackingTab.timesheet:
      return 'Время';
    case TimeTrackingTab.expenses:
      return 'Расходы';
    case TimeTrackingTab.reports:
      return 'Отчёты';
    case TimeTrackingTab.statistics:
      return 'Статистика';
    case TimeTrackingTab.invoices:
      return 'Счета';
    case TimeTrackingTab.clients:
      return 'Клиенты';
    case TimeTrackingTab.projects:
      return 'Проекты';
    case TimeTrackingTab.users:
      return 'Пользователи';
    case TimeTrackingTab.settings:
      return 'Настройки';
  }
}
