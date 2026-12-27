import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/time_tracking/data/datasources/time_entries_remote_data_source.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_admin_repositories.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_access.dart';
import 'package:kosta_legal/features/time_tracking/domain/weekly_reporting_lock.dart';
import 'package:kosta_legal/features/time_tracking/presentation/panels/tt_users_panel.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/tt_edit_unlock_sheet.dart';
import 'package:kosta_legal/features/time_tracking/time_tracking_composition.dart';

import '../accounting/accounting_test_support.dart';
import 'tt_invoices_test_support.dart';
import 'tt_reports_test_support.dart';

const _manager = User(
  id: 8,
  email: 'manager@example.com',
  displayName: 'Менеджер',
  role: 'Сотрудник',
  timeTrackingRole: 'manager',
);

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

void main() {
  test('unlock returns its end and falls back to the old address', () async {
    final paths = <String>[];
    final source = TimeEntriesRemoteDataSourceImpl(
      apiClient: ApiClient(
        sessionTokens: _Tokens(),
        gatewayBase: () => 'https://gw.test',
        httpClient: MockClient((request) async {
          paths.add(request.url.path);
          expect(jsonDecode(request.body), {'workDate': '2026-12-11'});
          return request.url.path.contains('time-tracking')
              ? http.Response('{}', 404)
              : http.Response('{"expiresAt":"2026-12-19T09:30:00Z"}', 200);
        }),
      ),
    );
    expect(
      await source.grantEditUnlock(authUserId: 2, workDate: '2026-12-11'),
      DateTime.utc(2026, 12, 19, 9, 30),
    );
    expect(paths, [
      '/api/v1/time-tracking/users/2/time-entry-edit-unlock',
      '/api/v1/users/2/time-entry-edit-unlock',
    ]);
  });

  test('managers open days for others, partners for themselves too', () {
    expect(canGrantEditUnlock(null, 2), isFalse);
    expect(canGrantEditUnlock(reportsEmployee, 2), isFalse);
    expect(canGrantEditUnlock(_manager, 2), isTrue);
    expect(canGrantEditUnlock(_manager, _manager.id), isFalse);
    expect(canGrantEditUnlock(reportsPartner, reportsPartner.id), isTrue);
  });

  test('the latest closed day changes on Monday noon in Tashkent', () {
    String day(DateTime now) => WeeklyReportingLock.latestClosedDay(now);
    expect(day(DateTime.utc(2026, 12, 14, 6, 59)), '2026-12-04');
    expect(day(DateTime.utc(2026, 12, 14, 7)), '2026-12-11');
    expect(day(DateTime.utc(2026, 12, 18, 8)), '2026-12-11');
    expect(day(DateTime.utc(2026, 12, 19, 8)), '2026-12-11');
  });

  testWidgets(
    'sheet opens the day and reports errors in place',
    (tester) async {
      final tracking = FakeTracking()
        ..failure = const ServerFailure('Недостаточно прав')
        ..unlockedUntil = DateTime(2026, 12, 19, 14, 30);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showTtEditUnlock(
                  context,
                  user: const TtUser(id: 2, name: 'Борис Юрист', email: ''),
                  tracking: tracking,
                  now: () => DateTime.utc(2026, 12, 18, 8),
                ),
                child: const Text('открыть'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('открыть'));
      await tester.pumpAndSettle();
      expect(find.text('11 дек 2026'), findsOneWidget);
      await tester.tap(find.text('Открыть на 24 часа'));
      await tester.pumpAndSettle();
      expect(tracking.calls, ['unlock 2 2026-12-11']);
      expect(find.text('Недостаточно прав'), findsOneWidget);

      tracking.failure = null;
      await tester.tap(find.text('Открыть на 24 часа'));
      await tester.pumpAndSettle();
      expect(find.text('Открыть закрытый день'), findsNothing);
      expect(find.textContaining('до 19.12.2026, 14:30'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  for (final (viewer, locks) in [(_manager, 1), (reportsEmployee, 0)]) {
    testWidgets('users panel for ${viewer.displayName}', (tester) async {
      final overview = FakeOverview()
        ..users = const [
          TtUser(id: 2, name: 'Борис Юрист', email: 'b@example.com'),
          TtUser(id: 3, name: 'Вера', email: 'v@example.com', blocked: true),
          TtUser(id: 8, name: 'Менеджер', email: 'm@example.com'),
        ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RepositoryProvider.value(
              value: TimeTrackingRouteDependencies(
                reports: FakeReports(),
                overview: overview,
                tracking: FakeTracking(),
                settings: FakeTeams(),
                expenses: FakeExpensesRepository(),
                invoices: FakeInvoices(),
                registry: FakeAccountingRepository(),
              ),
              child: TtUsersPanel(viewer: viewer),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.lock_open_rounded), findsNWidgets(locks));
      await tester.tap(find.text('Борис Юрист'));
      await tester.pumpAndSettle();
      expect(
        find.text('Открыть закрытый день'),
        locks == 1 ? findsOneWidget : findsNothing,
      );
    });
  }
}
