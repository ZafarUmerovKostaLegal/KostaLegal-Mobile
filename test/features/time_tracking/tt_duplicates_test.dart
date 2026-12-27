import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/core/theme/app_theme.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_projects_gateway.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_duplicates.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_duplicates_logic.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_duplicates_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_project_cubit.dart';
import 'package:kosta_legal/features/time_tracking/presentation/pages/project_duplicates_page.dart';

import 'tt_projects_test_support.dart';

const _ref = ProjectRef('alpha', 'deal');
const _period = ProjectPeriod('2026-12-01', '2026-12-31');

DuplicateEntry _entry(
  String id, {
  String day = '2026-12-10',
  String created = '2026-12-10T09:00:00Z',
}) => DuplicateEntry(
  id: id,
  userId: 2,
  workDate: day,
  userName: 'Мария Соколова',
  taskName: 'Drafting',
  note: 'Договор $id',
  hours: 1.5,
  amount: 300,
  currency: 'USD',
  createdAt: created,
);

DuplicateGroup _group(List<DuplicateEntry> entries, {String id = 'g1'}) =>
    DuplicateGroup(
      id: id,
      workDate: '2026-12-10',
      userId: 2,
      userName: 'Мария Соколова',
      taskName: 'Drafting',
      entries: entries,
    );

const _archived = ArchivedEntry(
  id: 'a1',
  workDate: '2026-12-05',
  userName: 'Пётр Партнёр',
  note: 'Старый повтор',
  hours: 2,
);

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

void main() {
  group('logic', () {
    test('keeps the earliest entry whatever the time zone', () {
      final groups = splitDuplicatesByDay([
        _group([
          _entry('none', created: ''),
          _entry('late', created: '2026-12-10T10:00:00Z'),
          _entry('early', created: '2026-12-10T14:00:00+05:00'),
        ]),
      ]);
      expect(groups.single.entries.map((e) => e.id), ['early', 'late', 'none']);
      expect(repeatedKeys(groups), {'2:late', '2:none'});
    });

    test('splits days and drops single entries', () {
      final groups = splitDuplicatesByDay([
        _group([
          _entry('a'),
          _entry('b'),
          _entry('c', day: '2026-12-11'),
          _entry('d', day: '2026-12-11'),
          _entry('e', day: '2026-12-12'),
        ]),
      ]);
      expect(groups.map((g) => g.id), ['g1__2026-12-10', 'g1__2026-12-11']);
      expect(groups.last.workDate, '2026-12-11');
    });

    test('the last entry of a group cannot be picked', () {
      final a = _entry('a');
      final b = _entry('b');
      final group = _group([a, b]);
      expect(canArchiveMore(group, {}, a), isTrue);
      expect(canArchiveMore(group, {b.key}, a), isFalse);
      expect(canArchiveMore(group, {b.key}, b), isTrue);
    });
  });

  test('gateway reads groups and sends the archive body', () async {
    final requests = <http.Request>[];
    final gateway = TtProjectsGateway(
      apiClient: ApiClient(
        sessionTokens: _Tokens(),
        gatewayBase: () => 'https://gw.test',
        httpClient: MockClient((request) async {
          requests.add(request);
          final path = request.url.path;
          final body = switch (path) {
            _ when path.endsWith('/archive') => {
              'archived_count': 1,
              'skipped_count': 1,
              'skipped': [
                {'entry_id': 'x', 'reason': 'on_invoice'},
              ],
            },
            _ when path.endsWith('/archived-time-entries') => {
              'items': [
                {'archive_id': 'a1', 'hours': 2, 'user_name': 'Мария'},
                {'archive_id': 'a2', 'is_restored': true},
              ],
            },
            _ when path.endsWith('/duplicate-time-entries') => {
              'groups': [
                {
                  'group_id': 'g1',
                  'auth_user_id': 2,
                  'work_date': '2026-12-10',
                  'entries': [
                    {
                      'entry_id': 'e1',
                      'auth_user_id': 2,
                      'work_date': '2026-12-10',
                      'hours': 1.499,
                      'rounded_hours': 1.5,
                      'billable_amount': 300,
                      'currency': 'USD',
                    },
                    {'entry_id': ''},
                  ],
                },
              ],
            },
            _ => <String, Object?>{},
          };
          return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
        }),
      ),
    );

    final groups = await gateway.duplicates(
      _ref,
      from: '2026-12-01',
      to: '2026-12-31',
    );
    expect(groups.single.entries.single.hours, 1.5);
    expect(groups.single.entries.single.amount, 300);
    expect(requests.last.url.queryParameters, {
      'dateFrom': '2026-12-01',
      'dateTo': '2026-12-31',
    });

    final result = await gateway.archiveDuplicates(_ref, [
      (groups.single, groups.single.entries.single),
    ]);
    expect(result.archived, 1);
    expect(result.skipped, ['on_invoice']);
    final sent = jsonDecode(requests.last.body) as Map;
    expect((sent['entries'] as List).single, {
      'authUserId': 2,
      'entryId': 'e1',
      'duplicateGroupId': 'g1',
      'userName': '',
      'taskName': '',
    });

    expect((await gateway.archivedEntries(_ref)).map((e) => e.id), ['a1']);
    await gateway.restoreEntry(_ref, 'a1');
    expect(requests.last.method, 'POST');
    expect(
      requests.last.url.path,
      '/api/v1/time-tracking/clients/alpha/projects/deal'
      '/archived-time-entries/a1/restore',
    );
  });

  group('cubit', () {
    late FakeProjects repository;
    late TtDuplicatesCubit cubit;

    setUp(() {
      repository = FakeProjects()
        ..duplicateGroups = [
          _group([_entry('a'), _entry('b')]),
        ];
      cubit = TtDuplicatesCubit(repository, _ref, _period);
      addTearDown(cubit.close);
    });

    test('never lets a whole group go to the archive', () async {
      await cubit.load();
      expect(cubit.state.picked, {'2:b'});
      final group = cubit.state.groups.single;
      cubit.toggle(group, group.entries.first);
      expect(cubit.state.picked, {'2:b'});
      expect(cubit.state.message, 'В группе должна остаться одна запись');
      cubit.toggle(group, group.entries.last);
      cubit.toggle(group, group.entries.first);
      expect(cubit.state.picked, {'2:a'});
    });

    test('archives and explains what was skipped', () async {
      await cubit.load();
      repository.skippedReasons = ['on_invoice'];
      await cubit.archive();
      expect(repository.archivedPairs, [('g1', 'b')]);
      expect(cubit.state.message, contains('Уже в счетах, не тронуты: 1.'));
      expect(cubit.state.groups, isEmpty);
      expect(cubit.state.busy, isFalse);
    });

    test('an empty selection sends nothing', () async {
      await cubit.load();
      cubit.clearPicked();
      await cubit.archive();
      expect(repository.archivedPairs, isEmpty);
      cubit.pickRepeats();
      expect(cubit.state.picked, {'2:b'});
    });

    test('keeps the selection when archiving fails', () async {
      await cubit.load();
      repository.failures['archiveDuplicates'] = 'Нет связи';
      await cubit.archive();
      expect(cubit.state.message, 'Нет связи');
      expect(cubit.state.picked, {'2:b'});
      expect(cubit.state.busy, isFalse);
    });

    test('shows the loading error', () async {
      repository.failures['duplicates'] = 'Недостаточно прав';
      await cubit.load();
      expect(cubit.state.error, 'Недостаточно прав');
      expect(cubit.state.loading, isFalse);
    });
  });

  testWidgets(
    'page archives repeats and restores entries',
    (tester) async {
      tester.view
        ..physicalSize = const Size(390, 1400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = FakeProjects()
        ..duplicateGroups = [
          _group([_entry('a'), _entry('b')]),
        ]
        ..archiveList = const [_archived];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ProjectDuplicatesPage(
            repository: repository,
            project: _ref,
            from: '2026-12-01',
            to: '2026-12-31',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 группа · 2 записи · 1 сотрудник'), findsOneWidget);
      expect(find.text('Останется'), findsOneWidget);

      await tester.tap(find.byTooltip('Восстановить'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Восстановить'));
      await tester.pumpAndSettle();
      expect(repository.calls, contains('restore deal a1'));
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      await tester.tap(find.text('В архив: 1'));
      await tester.pumpAndSettle();
      expect(repository.archivedPairs, isEmpty);
      await tester.tap(find.text('В архив').last);
      await tester.pumpAndSettle();
      expect(repository.archivedPairs, [('g1', 'b')]);
      expect(find.text('Дубликаты не найдены'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
