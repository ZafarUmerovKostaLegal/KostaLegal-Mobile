import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/time_tracking/data/repositories/tt_statistics_gateway.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_report_models.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_statistics.dart';
import 'package:kosta_legal/features/time_tracking/domain/tt_statistics_logic.dart';
import 'package:kosta_legal/features/time_tracking/presentation/bloc/tt_statistics_cubit.dart';

import 'tt_statistics_test_support.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  group('logic', () {
    test('a short span is shown by day with gaps', () {
      final bars = statsBars([statsDay(3, 8.5, 6), statsDay(1, 4)]);
      expect(bars.map((bar) => bar.hours), [4, 0, 8.5]);
      expect(bars.last.billable, 6);
      expect(bars.last.nonBillable, 2.5);
      expect(bars.first.label, startsWith('1 дек'));
      expect(statsBars([statsDay(1, 1), statsDay(31, 1)]), hasLength(31));
    });

    test('a long span is grouped and keeps every hour', () {
      final weeks = statsBars([
        statsDay(1, 4),
        StatsDay(date: DateTime(2027, 1, 20), hours: 2),
        StatsDay(date: DateTime(2027, 1, 22), hours: 3, billableHours: 9),
      ]);
      expect(weeks, hasLength(8));
      expect(weeks.last.hours, 5);
      expect(weeks.last.nonBillable, 2);
      final months = statsBars([
        statsDay(1, 4),
        StatsDay(date: DateTime(2027, 10, 20), hours: 2),
      ]);
      expect(months.length, inInclusiveRange(10, 12));
      expect(months.fold<double>(0, (sum, bar) => sum + bar.hours), 6);
      expect(statsBars([statsDay(1, 0)]), isEmpty);
    });

    test('pace counts only days with hours', () {
      final pace = statsPace([statsDay(1, 4), statsDay(2, 0), statsDay(3, 8)]);
      expect(pace?.average, 6);
      expect(pace?.peak.date.day, 3);
      expect(statsPace(const []), isNull);
    });

    test('money is never added across currencies', () {
      final money = statsMoneyByCurrency(const [
        mariaRow,
        petrRow,
        mariaRow,
        StatsRow(hours: 1, currency: 'EUR'),
      ]);
      expect(money.map((m) => (m.currency, m.amount, m.paid)), [
        ('USD', 3000, 1600),
        ('UZS', 3000000, 0),
      ]);
    });

    test('a payment in another currency stays in that currency', () {
      final money = statsMoneyByCurrency(const [
        StatsRow(amount: 100, paid: 5000, paymentCurrency: 'UZS'),
      ]);
      expect(money, const [
        StatsMoney('USD', 100, 0),
        StatsMoney('UZS', 0, 5000),
      ]);
    });

    test('row texts depend on the section', () {
      expect(statsRowText(mariaRow, StatsKind.project, withPeriod: false), (
        'Мария Соколова',
        'Drafting',
      ));
      expect(statsRowText(mariaRow, StatsKind.team, withPeriod: true), (
        'Мария Соколова',
        'Сделка с активами · Drafting · Декабрь 2026',
      ));
      expect(
        statsRowText(
          const StatsRow(client: '—', task: 'Emails'),
          StatsKind.person,
          withPeriod: false,
        ),
        ('Без названия', 'Emails'),
      );
      expect(statsRowsSpanMonths(const [mariaRow, petrRow]), isFalse);
      expect(
        statsRowsSpanMonths(const [mariaRow, StatsRow(period: 'Ноябрь 2026')]),
        isTrue,
      );
    });

    test('search looks through every field', () {
      const rows = [mariaRow, petrRow];
      expect(searchStatsRows(rows, ' альфа '), [mariaRow]);
      expect(searchStatsRows(rows, ''), rows);
      expect(
        searchSubjects(const [
          StatsSubject(id: '1', name: 'Сделка', note: 'Бета'),
        ], 'БЕТА'),
        hasLength(1),
      );
    });
  });

  group('gateway', () {
    late http.Request sent;
    late http.Response answer;
    late TtStatisticsGateway gateway;

    http.Response json(Object? body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: const {'content-type': 'application/json'},
    );

    setUp(
      () => gateway = TtStatisticsGateway(
        ApiClient(
          sessionTokens: _Tokens(),
          gatewayBase: () => 'https://gw.test',
          httpClient: MockClient((request) async {
            sent = request;
            return answer;
          }),
        ),
      ),
    );

    test('each section uses its own filter', () async {
      answer = json({});
      for (final (kind, key) in [
        (StatsKind.project, 'project_id'),
        (StatsKind.team, 'team_id'),
        (StatsKind.person, 'lawyer_id'),
      ]) {
        final report = await gateway.report(
          kind: kind,
          subjectId: 'x',
          from: '2026-12-01',
          to: '2026-12-31',
          page: 2,
        );
        expect(sent.url.path, '/api/v1/time-tracking/statistics/labor');
        expect(sent.url.queryParameters, {
          'date_from': '2026-12-01',
          'date_to': '2026-12-31',
          key: 'x',
          'sort': 'hours',
          'sort_dir': 'desc',
          'page': '2',
          'per_page': '200',
        });
        expect(report, const StatsReport());
      }
    });

    test('reads the whole report', () async {
      answer = json({
        'kpi': {
          'total_hours': 12.5,
          'billable_hours': 10,
          'paid_amount': 800,
          'paid_currency': 'usd',
          'rate_per_hour': 80,
          'billable_amount': '1500',
          'billable_currency': 'USD',
          'package_fees': 5,
        },
        'charts': {
          'hours_by_day': [
            {'date': '2026-12-03', 'billable_hours': 6, 'total_hours': 8.5},
            {'date': 'x'},
          ],
          'by_users': [
            {'name': 'А', 'billable_hours': 1, 'non_billable_hours': 2},
          ],
          'by_projects': null,
        },
        'detail': {
          'total': 201,
          'rows': [
            {
              'lawyer_name': 'Мария Соколова',
              'project_name': 'Сделка с активами',
              'client_name': 'Альфа Групп',
              'task_name': 'Drafting',
              'period_label': 'Декабрь 2026',
              'hours': 10,
              'billable_amount': 1500,
              'payment': 800,
              'currency': 'USD',
            },
          ],
        },
      });
      final report = await gateway.report(
        kind: StatsKind.team,
        subjectId: 't',
        from: '2026-12-01',
        to: '2026-12-31',
      );
      expect(
        report.summary,
        const StatsSummary(
          hours: 12.5,
          billableHours: 10,
          amount: 1500,
          paid: 800,
          paidPerHour: 80,
          packageFees: 5,
        ),
      );
      expect(report.summary.nonBillableHours, 2.5);
      expect(report.days, [statsDay(3, 8.5, 6)]);
      expect(report.people.single.hours, 3);
      expect(report.projects, isEmpty);
      expect(report.rows, const [mariaRow]);
      expect(report.complete, isFalse);
    });

    test('reads exact sums by currency from a newer server', () async {
      answer = json({
        'kpi': {
          'by_currency': [
            {'currency': 'usd', 'billable_amount': 10, 'paid_amount': 4},
            {'currency': 'UZS', 'billable_amount': 0, 'paid_amount': 900},
          ],
        },
        'detail': {
          'rows': [
            {'payment': 900, 'currency': 'USD', 'payment_currency': 'uzs'},
          ],
        },
      });
      final report = await gateway.report(
        kind: StatsKind.person,
        subjectId: '3',
        from: '2026-12-01',
        to: '2026-12-31',
      );
      expect(report.summary.money, const [
        StatsMoney('USD', 10, 4),
        StatsMoney('UZS', 0, 900),
      ]);
      expect(report.rows.single.paidCurrency, 'UZS');
    });

    test('reads teams and people', () async {
      answer = json({
        'teams': [
          {'id': 't', 'name': 'Команда'},
          {'name': 'без id'},
        ],
        'lawyers': [
          {'id': 5, 'name': '', 'email': 'a@test'},
        ],
      });
      final (:teams, :people) = await gateway.subjects();
      expect(sent.url.path, endsWith('/statistics/labor/meta'));
      expect(teams, const [StatsSubject(id: 't', name: 'Команда')]);
      expect(people, const [
        StatsSubject(id: '5', name: 'a@test', note: 'a@test'),
      ]);
    });

    test('passes on refusals and broken answers', () async {
      answer = json({'detail': 'Отчётность недоступна'}, 403);
      await expectLater(
        gateway.subjects(),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            contains('Отчётность недоступна'),
          ),
        ),
      );
      answer = http.Response('<html>', 200);
      await expectLater(gateway.subjects(), throwsA(isA<ServerException>()));
    });
  });

  group('cubit', () {
    late FakeStatistics repository;
    late FakeStatsProjects tracking;
    late TtStatisticsCubit cubit;
    const deal = StatsSubject(id: 'p2', name: 'Сделка');

    setUp(() {
      repository = FakeStatistics();
      tracking = FakeStatsProjects();
      cubit = TtStatisticsCubit(
        repository: repository,
        tracking: tracking,
        userId: 1,
        today: statsToday,
      );
    });

    tearDown(() => cubit.close());

    test('loads projects first and nothing else', () async {
      await cubit.load();
      expect(cubit.state.options?.map((o) => o.name), [
        'Аудит договоров',
        'Сделка с активами',
      ]);
      expect(cubit.state.loading, isFalse);
      expect(repository.calls, isEmpty);
    });

    test('remembers the choice of each section', () async {
      await cubit.load();
      await cubit.choose(deal);
      expect(repository.calls.last, 'project p2 2026-12-01 2026-12-31 1');
      expect(cubit.state.report, sampleStats);
      await cubit.show(StatsKind.team);
      expect(cubit.state.report, isNull);
      expect(cubit.state.subject, isNull);
      await cubit.show(StatsKind.person);
      expect(repository.calls.where((c) => c == 'subjects'), hasLength(1));
      await cubit.show(StatsKind.project);
      expect(cubit.state.subject, deal);
      expect(cubit.state.report, sampleStats);
    });

    test('a new period reloads the report', () async {
      await cubit.choose(deal);
      await cubit.setPeriod(cubit.state.period.shifted(-1));
      expect(repository.calls.last, 'project p2 2026-11-01 2026-11-30 1');
      await cubit.setPeriod(
        cubit.state.period.copyWith(granularity: TtPeriodGranularity.year),
      );
      expect(repository.calls.last, 'project p2 2026-01-01 2026-12-31 1');
      final count = repository.calls.length;
      await cubit.setPeriod(cubit.state.period);
      expect(repository.calls, hasLength(count));
    });

    test('a late answer does not replace a newer choice', () async {
      await cubit.load();
      final gate = repository.gate = Completer<void>();
      final first = cubit.choose(deal);
      await pumpEventQueue();
      repository
        ..gate = null
        ..answer = const StatsReport(rows: [petrRow], total: 1);
      await cubit.choose(const StatsSubject(id: 'p1', name: 'Аудит'));
      repository.answer = sampleStats;
      gate.complete();
      await first;
      expect(cubit.state.report?.rows, const [petrRow]);
    });

    test('loads the remaining rows page by page', () async {
      repository.pages = (page) =>
          StatsReport(rows: [if (page <= 3) mariaRow], total: 3);
      final more = <bool>[];
      cubit.stream.listen((state) => more.add(state.loadingMore));
      await cubit.choose(deal);
      await pumpEventQueue();
      expect(cubit.state.report?.rows, hasLength(3));
      expect(cubit.state.report?.complete, isTrue);
      expect(more, contains(true));
      expect(cubit.state.loadingMore, isFalse);
    });

    test('stops after the page limit or an empty page', () async {
      repository.pages = (_) =>
          const StatsReport(rows: [mariaRow], total: 5000);
      await cubit.choose(deal);
      expect(cubit.state.report?.rows, hasLength(TtStatisticsCubit.maxPages));
      expect(cubit.state.loadingMore, isFalse);
      repository
        ..calls.clear()
        ..pages = (page) =>
            StatsReport(rows: [if (page == 1) mariaRow], total: 9);
      await cubit.load();
      expect(repository.calls, hasLength(2));
      expect(cubit.state.loadingMore, isFalse);
    });

    test('a failed page keeps what is loaded', () async {
      repository
        ..pages = ((_) => const StatsReport(rows: [mariaRow], total: 3))
        ..reportFailure = 'Нет связи'
        ..failingPage = 2;
      await cubit.choose(deal);
      expect(cubit.state.error, 'Нет связи');
      expect(cubit.state.report?.rows, hasLength(1));
      expect(cubit.state.loadingMore, isFalse);
    });

    test('failed lists can be retried', () async {
      tracking.failure = 'Нет связи';
      await cubit.load();
      expect(cubit.state.error, 'Нет связи');
      expect(cubit.state.subjectsLoading, isFalse);
      tracking.failure = null;
      await cubit.load();
      expect(cubit.state.error, isNull);
      expect(cubit.state.options, hasLength(2));
    });
  });
}
