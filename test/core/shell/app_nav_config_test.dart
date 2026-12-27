import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/core/shell/app_nav_config.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';

void main() {
  Set<AppNavId> visible(
    String? role, {
    String? position,
    String? tt,
    String email = 'user@example.test',
    bool loading = false,
  }) => getVisibleAppNavItems(
    User(
      id: 1,
      email: email,
      displayName: '',
      role: role,
      position: position,
      timeTrackingRole: tt,
    ),
    loading: loading,
  ).map((item) => item.id).toSet();

  test('an employee sees the limited module set', () {
    expect(visible('Сотрудник', tt: 'user'), {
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
      AppNavId.internalCommunication,
      AppNavId.help,
      AppNavId.faq,
    });
  });

  test('an administrator sees no partner modules', () {
    final ids = visible('Администратор', tt: 'manager');
    expect(
      ids,
      containsAll([
        AppNavId.inventory,
        AppNavId.attendance,
        AppNavId.callSchedule,
        AppNavId.contacts,
      ]),
    );
    for (final id in [AppNavId.admin, AppNavId.accounting, AppNavId.hr]) {
      expect(ids, isNot(contains(id)));
    }
  });

  test('a partner sees partner modules but not contacts', () {
    final ids = visible('Партнёр', tt: 'manager');
    expect(
      ids,
      containsAll([
        AppNavId.admin,
        AppNavId.accounting,
        AppNavId.hr,
        AppNavId.attendance,
        AppNavId.legalHub,
      ]),
    );
    expect(ids, isNot(contains(AppNavId.contacts)));
  });

  test('an office manager sees attendance but not Legal Hub', () {
    final ids = visible('Офис менеджер', tt: 'user');
    expect(ids, containsAll([AppNavId.attendance, AppNavId.inventory]));
    for (final id in [
      AppNavId.legalHub,
      AppNavId.admin,
      AppNavId.contacts,
      AppNavId.accounting,
    ]) {
      expect(ids, isNot(contains(id)));
    }
  });

  test('the main administrator sees everything except IT security', () {
    expect(
      visible('Главный администратор', tt: 'manager'),
      AppNavId.values.toSet()..remove(AppNavId.itSecurity),
    );
  });

  test('an employee with a partner-level position gets partner modules', () {
    for (final position in ['Партнёр', 'IT specialist']) {
      final ids = visible('Сотрудник', position: position, tt: 'user');
      expect(
        ids,
        containsAll([AppNavId.admin, AppNavId.accounting, AppNavId.hr]),
        reason: position,
      );
      expect(ids, isNot(contains(AppNavId.inventory)));
    }
  });

  test('time tracking and expenses need their roles', () {
    expect(visible('Партнёр'), isNot(contains(AppNavId.timeTracking)));
    expect(visible(null), isNot(contains(AppNavId.expenses)));
  });

  test('restricted accounts see only their modules', () {
    for (final email in [
      'smallmeetingroom@kostalegal.com',
      'largemeetingroom@kostalegal.com',
    ]) {
      expect(visible('Сотрудник', email: email, tt: 'user'), {
        AppNavId.home,
        AppNavId.callSchedule,
      });
    }
    expect(visible('Администратор', email: 'znurmatov@kostalegal.com'), {
      AppNavId.home,
      AppNavId.timeTracking,
      AppNavId.fileManager,
    });
  });

  test('IT security is visible to its two logins once loaded', () {
    const email = 'aakhmadjonov@kostalegal.com';
    expect(visible('Сотрудник', email: email), contains(AppNavId.itSecurity));
    expect(
      visible('Партнёр', email: 'zumerov@kostalegal.com'),
      contains(AppNavId.itSecurity),
    );
    expect(
      visible('Сотрудник', email: email, loading: true),
      isNot(contains(AppNavId.itSecurity)),
    );
  });

  test('nested routes match complete path segments only', () {
    final item = appNavDefinitions.singleWhere(
      (item) => item.id == AppNavId.timeTracking,
    );
    expect(
      navItemMatchesLocation(item, AppRoutes.timeTrackingReportPreview),
      isTrue,
    );
    expect(
      navItemMatchesLocation(item, '${AppRoutes.timeTracking}-related'),
      isFalse,
    );
  });
}
