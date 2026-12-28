import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/file_manager/domain/file_admin_models.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/audit_cubit.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/erase_cubit.dart';
import 'package:kosta_legal/features/file_manager/presentation/bloc/monitoring_cubit.dart';

import 'file_admin_support.dart';
import 'file_test_support.dart';

void main() {
  group('monitoring', () {
    late FakeAdmin admin;
    late DateTime now;
    late MonitoringCubit cubit;
    setUp(() {
      admin = FakeAdmin();
      now = DateTime(2026, 5, 4, 12);
      cubit = MonitoringCubit(repository: admin, now: () => now);
      addTearDown(cubit.close);
    });

    test('opens with a password', () async {
      await cubit.unlock('secret');
      expect(cubit.state.unlocked, isTrue);
      expect(cubit.state.stats!.documents, 40);
      expect(cubit.state.updatedAt, now);
      expect(admin.calls, ['unlock secret', 'stats pass']);
    });

    test('a wrong password explains itself', () async {
      admin.error = 'Неверный пароль';
      await cubit.unlock('x');
      expect(cubit.state.unlocked, isFalse);
      expect(cubit.state.error, 'Неверный пароль');
    });

    test('expired or refused passes ask for the password again', () async {
      admin.passUntil = DateTime(2026, 5, 4, 13);
      await cubit.unlock('secret');
      now = DateTime(2026, 5, 4, 14);
      await cubit.load();
      expect(cubit.state.unlocked, isFalse);
      expect(cubit.state.error, contains('истекла'));

      admin.passUntil = null;
      await cubit.unlock('secret');
      admin
        ..error = 'locked'
        ..status = monitoringLocked;
      await cubit.load();
      expect(cubit.state.unlocked, isFalse);
      expect(cubit.state.stats, isNull);
    });

    test('other errors keep the numbers', () async {
      await cubit.unlock('secret');
      admin.error = 'Сбой';
      expect(await cubit.rebuild(), 'Сбой');
      await cubit.load();
      expect(cubit.state.unlocked, isTrue);
      expect(cubit.state.stats, isNotNull);
      expect(cubit.state.error, 'Сбой');
    });
  });

  test('audit pages without repeats', () async {
    final admin = FakeAdmin()..total = 3;
    final cubit = AuditCubit(repository: admin);
    addTearDown(cubit.close);
    await cubit.load();
    expect(cubit.state.hasMore, isTrue);
    await cubit.more();
    expect(admin.calls, ['audit 100 0', 'audit 100 2']);
    expect(cubit.state.items.length, 2);
    expect(cubit.state.hasMore, isFalse);
    await cubit.filter((
      query: 'иск',
      actions: {},
      userId: null,
      matterId: null,
    ));
    expect(admin.filters.last.query, 'иск');
    admin.error = 'Сбой';
    await cubit.load();
    expect(cubit.state.error, 'Сбой');
    expect(cubit.state.items, isNotEmpty);
  });

  test('erase counts freed space and failures', () async {
    final admin = FakeAdmin();
    final cubit = EraseCubit(matters: FakeMatters(), admin: admin);
    addTearDown(cubit.close);
    await cubit.load();
    expect(cubit.state.entries.length, 2);
    expect(cubit.state.erasable.map((item) => item.id), ['t1']);
    expect(await cubit.erase(cubit.state.erasable), (bytes: 2048, failed: 0));
    admin.error = 'Сбой';
    expect(await cubit.erase(cubit.state.erasable), (bytes: 0, failed: 1));
    expect(cubit.state.busy, isFalse);
  });

  test('an empty rule has no terms', () {
    expect(const RuleTerms().isEmpty, isTrue);
    expect(const RuleTerms(note: 'x').isEmpty, isFalse);
  });
}
