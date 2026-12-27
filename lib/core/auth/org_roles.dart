import 'account_access.dart';

String normalizeOrgRoleKey(String? role) {
  return (role ?? '')
      .trim()
      .toLowerCase()
      .replaceAll('ё', 'е')
      .replaceAll('-', ' ')
      .replaceAll(RegExp(r'\s+'), ' ');
}

bool isOfficeManagerRole(String? role) =>
    normalizeOrgRoleKey(role) == 'офис менеджер';

bool isPartnerOrgRole(String? role, [String? position]) {
  final kr = normalizeOrgRoleKey(role);
  if (kr.contains('партнер') || kr.contains('partner')) return true;
  final kp = normalizeOrgRoleKey(position);
  return kp.contains('партнер') ||
      kp.contains('partner') ||
      kp == 'it specialist';
}

bool hasPartnerAccess(String? role, [String? position]) {
  if (normalizeOrgRoleKey(role) == 'главный администратор') return true;
  return isPartnerOrgRole(role, position);
}

bool canAccessAdminPanel(String? role, [String? position]) {
  final k = normalizeOrgRoleKey(role);
  if (k == 'главный администратор' || k == 'администратор') return true;
  return isPartnerOrgRole(role, position);
}

bool canAccessAdminOnlyModules(String? role) {
  final k = normalizeOrgRoleKey(role);
  return k == 'главный администратор' || k == 'администратор';
}

bool canAccessAttendance(String? role, [String? position]) {
  final k = normalizeOrgRoleKey(role);
  if (k.contains('администратор') || isOfficeManagerRole(role)) return true;
  return isPartnerOrgRole(role, position);
}

bool canAccessTimeTracking({
  required String? email,
  required String? timeTrackingRole,
}) {
  if (isScheduleOnlyAccount(email)) return true;
  final tt = (timeTrackingRole ?? '').trim().toLowerCase();
  return tt == 'user' || tt == 'manager';
}

bool canAccessExpensesSection(String? role) =>
    normalizeOrgRoleKey(role).isNotEmpty;

bool isItOrgRole(String? role) {
  return normalizeOrgRoleKey(role).contains('it');
}

bool hasFullTicketAccessRole(String? role, [String? position]) =>
    isItOrgRole(role) || canAccessAdminPanel(role, position);

bool canManageInternalExtensions(String? role, [String? position]) =>
    hasFullTicketAccessRole(role, position) || isOfficeManagerRole(role);

bool canManageTicket({
  required String? role,
  String? position,
  required int? currentUserId,
  required int ticketAuthorId,
}) {
  if (hasFullTicketAccessRole(role, position)) return true;
  if (currentUserId != null && currentUserId == ticketAuthorId) return true;
  return false;
}
