import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/auth/org_roles.dart';

void main() {
  test(
    'normalizes spelling, separators and whitespace in organization roles',
    () {
      expect(normalizeOrgRoleKey('  ОФИС-МЕНЕДЖЕР  '), 'офис менеджер');
      expect(isPartnerOrgRole(null, ' Старший партнёр '), isTrue);
      expect(isPartnerOrgRole(null), isFalse);
    },
  );

  test('partners and administrators see their intended modules', () {
    expect(canAccessAdminPanel(null, 'Партнёр'), isTrue);
    expect(canAccessAttendance(null, 'Партнёр'), isTrue);
    expect(canAccessAdminOnlyModules('Партнёр'), isFalse);
    expect(canAccessAdminOnlyModules('Главный Администратор'), isTrue);
    expect(canAccessAttendance('Сотрудник'), isFalse);
  });

  test('the IT specialist position has partner access', () {
    expect(isPartnerOrgRole('Сотрудник', 'IT Specialist'), isTrue);
    expect(hasPartnerAccess('Сотрудник', 'IT-specialist'), isTrue);
    expect(hasPartnerAccess('Главный администратор'), isTrue);
    expect(hasPartnerAccess('Администратор'), isFalse);
    expect(hasPartnerAccess('Сотрудник', 'Junior IT specialist'), isFalse);
  });

  test('time tracking needs its own role unless schedule-only', () {
    bool access(String? role, [String? email]) =>
        canAccessTimeTracking(email: email, timeTrackingRole: role);
    expect(access(' Manager '), isTrue);
    expect(access('user'), isTrue);
    expect(access('admin'), isFalse);
    expect(access(null), isFalse);
    expect(access(null, 'znurmatov@kostalegal.com'), isTrue);
  });

  test('expenses need any organization role', () {
    expect(canAccessExpensesSection('Сотрудник'), isTrue);
    expect(canAccessExpensesSection(' '), isFalse);
    expect(canAccessExpensesSection(null), isFalse);
  });

  test('a ticket is manageable by its author or an organization manager', () {
    expect(
      canManageTicket(role: 'Сотрудник', currentUserId: 7, ticketAuthorId: 7),
      isTrue,
    );
    expect(
      canManageTicket(role: 'Сотрудник', currentUserId: 7, ticketAuthorId: 8),
      isFalse,
    );
    expect(
      canManageTicket(
        role: 'Сотрудник',
        position: 'IT specialist',
        currentUserId: null,
        ticketAuthorId: 8,
      ),
      isTrue,
    );
    for (final role in ['IT отдел', 'Администратор', 'Партнёр']) {
      expect(hasFullTicketAccessRole(role), isTrue, reason: role);
    }
    expect(hasFullTicketAccessRole('Офис менеджер'), isFalse);
    expect(hasFullTicketAccessRole(null), isFalse);
  });

  test('an office manager sees attendance and edits internal numbers', () {
    expect(isOfficeManagerRole(' Офис-Менеджер '), isTrue);
    expect(isOfficeManagerRole('Сотрудник'), isFalse);
    expect(canAccessAttendance('Офис менеджер'), isTrue);
    expect(canManageInternalExtensions('Офис-менеджер'), isTrue);
    expect(canManageInternalExtensions('IT отдел'), isTrue);
    expect(canManageInternalExtensions('Сотрудник', 'Partner'), isTrue);
    expect(canManageInternalExtensions('Сотрудник'), isFalse);
  });
}
