import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/router/route_access.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';

User _user({
  String? role,
  String? position,
  String? tt,
  String email = 'user@example.test',
  Map<String, dynamic> permissions = const {},
}) => User(
  id: 1,
  email: email,
  displayName: 'User',
  role: role,
  position: position,
  timeTrackingRole: tt,
  permissions: permissions,
);

void main() {
  test('nested accounting and admin routes need partner access', () {
    const paths = [
      AppRoutes.accounting,
      AppRoutes.accountingInvoices,
      AppRoutes.accountingCard,
      AppRoutes.hr,
      AppRoutes.admin,
      '/admin/user/5',
    ];
    for (final path in paths) {
      expect(
        routeAccessRedirect(_user(role: 'Администратор'), path),
        AppRoutes.home,
        reason: path,
      );
      expect(routeAccessRedirect(_user(role: 'Партнёр'), path), isNull);
      expect(
        routeAccessRedirect(
          _user(role: 'Сотрудник', position: 'IT specialist'),
          path,
        ),
        isNull,
      );
    }
  });

  test('hidden but open modules still accept direct links', () {
    final employee = _user(role: 'Сотрудник');
    for (final path in [
      AppRoutes.inventory,
      AppRoutes.callSchedule,
      AppRoutes.ticketDetailPath('uuid'),
    ]) {
      expect(routeAccessRedirect(employee, path), isNull, reason: path);
    }
  });

  test('expense moderation and cash fall back to expenses', () {
    final employee = _user(role: 'Сотрудник');
    final administrator = _user(role: 'Администратор');
    final partner = _user(role: 'Партнёр');
    for (final path in [AppRoutes.expensesRequests, AppRoutes.expensesReport]) {
      expect(routeAccessRedirect(employee, path), AppRoutes.expenses);
      expect(routeAccessRedirect(administrator, path), isNull);
    }
    expect(
      routeAccessRedirect(administrator, AppRoutes.expensesCash),
      AppRoutes.expenses,
    );
    expect(routeAccessRedirect(partner, AppRoutes.expensesCash), isNull);
    expect(routeAccessRedirect(employee, '/expenses/42'), isNull);
    expect(routeAccessRedirect(_user(), '/expenses/42'), AppRoutes.home);
  });

  test('shared expense pages are closed to a plain employee', () {
    final employee = _user(role: 'Сотрудник');
    final partner = _user(role: 'Сотрудник', position: 'Partner');
    final office = _user(role: 'Офис менеджер');
    for (final path in [
      AppRoutes.expensesPartners,
      AppRoutes.expensesCorporateCard,
    ]) {
      expect(routeAccessRedirect(employee, path), AppRoutes.expenses);
      expect(routeAccessRedirect(partner, path), isNull);
      expect(routeAccessRedirect(office, path), isNull);
    }
    expect(routeAccessRedirect(employee, '/expenses/clients'), isNull);
    expect(routeAccessRedirect(office, AppRoutes.expensesRequests), isNull);
    for (final path in [AppRoutes.expensesReport, AppRoutes.expensesCash]) {
      expect(routeAccessRedirect(office, path), AppRoutes.expenses);
    }
  });

  test('time tracking pages check their own permissions', () {
    final manager = _user(role: 'Сотрудник', tt: 'manager');
    final noReports = _user(
      role: 'Партнёр',
      tt: 'manager',
      permissions: {'time_tracking_can_view_reports': false},
    );
    expect(
      routeAccessRedirect(manager, AppRoutes.timeTrackingReportPreview),
      isNull,
    );
    expect(
      routeAccessRedirect(noReports, AppRoutes.timeTrackingReportPreview),
      AppRoutes.timeTracking,
    );
    for (final path in [
      AppRoutes.timeTrackingNewInvoice,
      AppRoutes.timeTrackingInvoicePath('inv/1'),
      AppRoutes.timeTrackingNewProject,
      '/time-tracking/project/p1/duplicates',
    ]) {
      expect(routeAccessRedirect(manager, path), AppRoutes.timeTracking);
      expect(routeAccessRedirect(noReports, path), isNull);
    }
    expect(
      routeAccessRedirect(
        _user(role: 'Партнёр'),
        AppRoutes.projectDetailPath('p'),
      ),
      AppRoutes.home,
    );
  });

  test('restricted accounts stay inside their modules', () {
    final room = _user(
      role: 'Сотрудник',
      email: 'smallmeetingroom@kostalegal.com',
    );
    final schedule = _user(
      role: 'Администратор',
      tt: 'manager',
      email: 'znurmatov@kostalegal.com',
    );
    expect(routeAccessRedirect(room, AppRoutes.home), isNull);
    expect(routeAccessRedirect(room, AppRoutes.callSchedule), isNull);
    for (final path in [
      AppRoutes.tickets,
      AppRoutes.ticketDetailPath('uuid'),
      AppRoutes.kostaDailyRoomPath(3),
    ]) {
      expect(routeAccessRedirect(room, path), AppRoutes.home);
      expect(routeAccessRedirect(schedule, path), AppRoutes.home);
    }
    expect(routeAccessRedirect(schedule, AppRoutes.timeTracking), isNull);
    expect(routeAccessRedirect(schedule, AppRoutes.fileManager), isNull);
    expect(
      routeAccessRedirect(schedule, AppRoutes.projectDetailPath('p')),
      AppRoutes.timeTracking,
    );
  });
}
