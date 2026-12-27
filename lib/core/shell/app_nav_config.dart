import 'package:flutter/material.dart';

import '../../features/auth/domain/entities/user.dart';
import '../auth/account_access.dart';
import '../auth/org_roles.dart';
import '../router/app_routes.dart';

enum AppNavId {
  home,
  legalHub,
  fileManager,
  timeTracking,
  expenses,
  todo,
  tickets,
  correspondence,
  accounting,
  hr,
  kostaDaily,
  vacationSchedule,
  inventory,
  admin,
  attendance,
  callSchedule,
  rules,
  contacts,
  internalCommunication,
  help,
  faq,
  itSecurity,
}

class AppNavItemDef {
  const AppNavItemDef({
    required this.id,
    required this.path,
    required this.label,
    required this.icon,
  });

  final AppNavId id;
  final String path;
  final String label;
  final IconData icon;
}

const _employeeNavIds = {
  AppNavId.home,
  AppNavId.legalHub,
  AppNavId.fileManager,
  AppNavId.timeTracking,
  AppNavId.expenses,
  AppNavId.todo,
  AppNavId.tickets,
  AppNavId.correspondence,
  AppNavId.kostaDaily,
  AppNavId.vacationSchedule,
  AppNavId.rules,
  AppNavId.help,
  AppNavId.faq,
  AppNavId.internalCommunication,
  AppNavId.itSecurity,
};

const _partnerNavIds = {AppNavId.accounting, AppNavId.hr, AppNavId.admin};

const _meetingRoomNavIds = {AppNavId.home, AppNavId.callSchedule};

const _scheduleOnlyNavIds = {
  AppNavId.home,
  AppNavId.timeTracking,
  AppNavId.fileManager,
};

const appNavDefinitions = <AppNavItemDef>[
  AppNavItemDef(
    id: AppNavId.home,
    path: AppRoutes.home,
    label: 'Главная',
    icon: Icons.home_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.legalHub,
    path: AppRoutes.legalHub,
    label: 'Legal Hub',
    icon: Icons.balance_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.fileManager,
    path: AppRoutes.fileManager,
    label: 'Файловый менеджер',
    icon: Icons.folder_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.timeTracking,
    path: AppRoutes.timeTracking,
    label: 'Учёт времени',
    icon: Icons.timer_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.expenses,
    path: AppRoutes.expenses,
    label: 'Расходы',
    icon: Icons.account_balance_wallet_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.todo,
    path: AppRoutes.todo,
    label: 'Список дел',
    icon: Icons.checklist_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.tickets,
    path: AppRoutes.tickets,
    label: 'IT-заявки',
    icon: Icons.confirmation_number_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.correspondence,
    path: AppRoutes.correspondence,
    label: 'Корреспонденция',
    icon: Icons.mail_outline,
  ),
  AppNavItemDef(
    id: AppNavId.accounting,
    path: AppRoutes.accounting,
    label: 'Бухгалтерия',
    icon: Icons.calculate_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.hr,
    path: AppRoutes.hr,
    label: 'HR',
    icon: Icons.badge_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.kostaDaily,
    path: AppRoutes.kostaDaily,
    label: 'Kosta Daily',
    icon: Icons.forum_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.vacationSchedule,
    path: AppRoutes.vacationSchedule,
    label: 'График отпусков',
    icon: Icons.beach_access_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.inventory,
    path: AppRoutes.inventory,
    label: 'Инвентаризация',
    icon: Icons.inventory_2_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.admin,
    path: AppRoutes.admin,
    label: 'Админ-панель',
    icon: Icons.settings_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.attendance,
    path: AppRoutes.attendance,
    label: 'Посещаемость',
    icon: Icons.access_time_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.callSchedule,
    path: AppRoutes.callSchedule,
    label: 'Расписание звонков',
    icon: Icons.phone_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.rules,
    path: AppRoutes.rules,
    label: 'Правила',
    icon: Icons.description_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.contacts,
    path: AppRoutes.contacts,
    label: 'Контакты',
    icon: Icons.contacts_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.internalCommunication,
    path: AppRoutes.internalCommunication,
    label: 'Внутренняя связь',
    icon: Icons.phone_in_talk_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.help,
    path: AppRoutes.help,
    label: 'Помощь',
    icon: Icons.help_outline,
  ),
  AppNavItemDef(
    id: AppNavId.faq,
    path: AppRoutes.faq,
    label: 'FAQ',
    icon: Icons.quiz_outlined,
  ),
  AppNavItemDef(
    id: AppNavId.itSecurity,
    path: AppRoutes.itSecurity,
    label: 'IT-безопасность',
    icon: Icons.shield_outlined,
  ),
];

bool canOpenModule(User? user, AppNavId id) {
  final email = user?.email;
  if (isScheduleOnlyAccount(email)) return _scheduleOnlyNavIds.contains(id);
  if (isMeetingRoomAccount(email)) return _meetingRoomNavIds.contains(id);

  final role = user?.role;
  final position = user?.position;
  return switch (id) {
    AppNavId.accounting ||
    AppNavId.hr ||
    AppNavId.admin => hasPartnerAccess(role, position),
    AppNavId.expenses => canAccessExpensesSection(role),
    AppNavId.timeTracking => canAccessTimeTracking(
      email: email,
      timeTrackingRole: user?.timeTrackingRole,
    ),
    AppNavId.attendance => canAccessAttendance(role, position),
    AppNavId.contacts => canAccessAdminOnlyModules(role),
    AppNavId.legalHub => canAccessLegalHub(
      email,
      role: role,
      position: position,
    ),
    AppNavId.itSecurity => canAccessItSecurity(email),
    _ => true,
  };
}

List<AppNavItemDef> getVisibleAppNavItems(User? user, {bool loading = false}) {
  if (loading) {
    return appNavDefinitions
        .where((item) => item.id != AppNavId.itSecurity)
        .toList();
  }
  final limitToEmployee =
      !isRestrictedAccount(user?.email) &&
      normalizeOrgRoleKey(user?.role).contains('сотрудник');

  return appNavDefinitions.where((item) {
    if (!canOpenModule(user, item.id)) return false;
    return !limitToEmployee ||
        _employeeNavIds.contains(item.id) ||
        _partnerNavIds.contains(item.id);
  }).toList();
}

bool navItemMatchesLocation(AppNavItemDef item, String location) {
  if (item.path == AppRoutes.home) {
    return location == AppRoutes.home || location == '/';
  }
  return location == item.path || location.startsWith('${item.path}/');
}
