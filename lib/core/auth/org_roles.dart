import 'account_access.dart';

String normalizeOrgRoleKey(String? role) {
  return (role ?? '')
      .trim()
      .toLowerCase()
      .replaceAll('ё', 'е')
      .replaceAll('-', ' ')
      .replaceAll(RegExp(r'\s+'), ' ');
}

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
  if (k.contains('администратор')) return true;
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

bool hasFullTicketAccessRole(String? role) {
  final k = normalizeOrgRoleKey(role);
  if (k.isEmpty) return false;
  if (k.contains('it')) return true;
  if (k == 'администратор' || k == 'главный администратор') return true;
  if (k.contains('партнер') || k.contains('partner')) return true;
  if (k.contains('офис менеджер') || k.contains('офис-менеджер')) return true;
  if (k.contains('office manager')) return true;
  return false;
}

bool canManageTicket({
  required String? role,
  required int? currentUserId,
  required int ticketAuthorId,
}) {
  if (hasFullTicketAccessRole(role)) return true;
  if (currentUserId != null && currentUserId == ticketAuthorId) return true;
  return false;
}
