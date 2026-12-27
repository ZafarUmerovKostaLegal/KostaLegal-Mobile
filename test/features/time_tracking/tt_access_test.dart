import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_access.dart';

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
  test('tabs depend on the time tracking role', () {
    expect(getVisibleTimeTrackingTabs(null), isEmpty);
    expect(getVisibleTimeTrackingTabs(_user(role: 'Партнёр')), isEmpty);
    expect(
      getVisibleTimeTrackingTabs(_user(role: 'Партнёр', tt: 'user')),
      kTimeTrackingLimitedTabs,
    );
    expect(
      getVisibleTimeTrackingTabs(_user(role: 'Партнёр', tt: 'manager')),
      kTimeTrackingAllTabs,
    );
  });

  test('invoices are limited to finance positions, admins and partners', () {
    bool visible(String role, [String? position]) => getVisibleTimeTrackingTabs(
      _user(role: role, position: position, tt: 'manager'),
    ).contains(TimeTrackingTab.invoices);
    expect(visible('Сотрудник'), isFalse);
    expect(visible('Сотрудник', ' Accountant '), isTrue);
    expect(visible('Сотрудник', 'IT specialist'), isTrue);
    expect(visible('Администратор'), isTrue);
    expect(canManageInvoices(null), isFalse);
  });

  test('a denied report permission hides reports', () {
    final tabs = getVisibleTimeTrackingTabs(
      _user(
        role: 'Партнёр',
        tt: 'manager',
        permissions: {'time_tracking_can_view_reports': false},
      ),
    );
    expect(tabs, isNot(contains(TimeTrackingTab.reports)));
    expect(tabs, isNot(contains(TimeTrackingTab.statistics)));
  });

  test('the schedule-only account gets just the timesheet', () {
    final user = _user(
      role: 'Администратор',
      tt: 'manager',
      email: 'znurmatov@kostalegal.com',
    );
    expect(getVisibleTimeTrackingTabs(user), [TimeTrackingTab.timesheet]);
    expect(canManageInvoices(user), isFalse);
  });

  test('settings management follows role, position or permission', () {
    expect(canManageTimeTrackingSettings(_user(role: 'Сотрудник')), isFalse);
    expect(
      canManageTimeTrackingSettings(
        _user(role: 'Сотрудник', position: 'Партнёр'),
      ),
      isTrue,
    );
    expect(
      canManageTimeTrackingSettings(
        _user(permissions: {'time_tracking_can_manage_org_users': true}),
      ),
      isTrue,
    );
  });
}
