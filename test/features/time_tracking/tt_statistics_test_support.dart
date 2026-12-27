import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/timesheet_project_option.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_statistics.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/time_tracking_repository.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_statistics_repository.dart';

final statsToday = DateTime(2026, 12, 17);

StatsDay statsDay(int day, double hours, [double? billable]) => StatsDay(
  date: DateTime(2026, 12, day),
  hours: hours,
  billableHours: billable ?? hours,
);

const mariaRow = StatsRow(
  person: 'Мария Соколова',
  project: 'Сделка с активами',
  client: 'Альфа Групп',
  task: 'Drafting',
  period: 'Декабрь 2026',
  hours: 10,
  amount: 1500,
  paid: 800,
);

const petrRow = StatsRow(
  person: 'Пётр Партнёр',
  project: 'Аудит договоров',
  client: 'Бета Банк',
  task: 'Court hearing',
  period: 'Декабрь 2026',
  hours: 2.5,
  amount: 3000000,
  currency: 'UZS',
);

final sampleStats = StatsReport(
  summary: const StatsSummary(
    hours: 12.5,
    billableHours: 10,
    amount: 1500,
    paid: 800,
    paidPerHour: 80,
  ),
  days: [statsDay(1, 4), statsDay(3, 8.5, 6)],
  people: [
    for (var i = 1; i <= 7; i++)
      StatsShare(name: 'Юрист $i', billableHours: 8.0 - i, nonBillableHours: 1),
  ],
  projects: const [
    StatsShare(name: 'Проект сделки', billableHours: 10, nonBillableHours: 2.5),
  ],
  clients: const [
    StatsShare(name: 'Клиент Альфа', billableHours: 10, nonBillableHours: 0),
  ],
  rows: const [mariaRow],
  total: 1,
);

class FakeStatistics implements TtStatisticsRepository {
  StatsReport answer = sampleStats;
  List<StatsSubject> people = const [
    StatsSubject(id: '3', name: 'Пётр Партнёр', note: 'petr@test'),
  ];
  String? subjectsFailure;
  String? reportFailure;
  int? failingPage;
  Completer<void>? gate;
  StatsReport Function(int page)? pages;
  final calls = <String>[];

  @override
  Future<({List<StatsSubject> teams, List<StatsSubject> people})>
  subjects() async {
    calls.add('subjects');
    if (subjectsFailure case final text?) throw ServerException(text);
    return (
      teams: const [StatsSubject(id: 't1', name: 'Команда Алишера')],
      people: people,
    );
  }

  @override
  Future<StatsReport> report({
    required StatsKind kind,
    required String subjectId,
    required String from,
    required String to,
    int page = 1,
  }) async {
    calls.add('${kind.name} $subjectId $from $to $page');
    await gate?.future;
    if (reportFailure case final text?
        when failingPage == null || failingPage == page) {
      throw ServerException(text);
    }
    return pages?.call(page) ?? answer;
  }
}

class FakeStatsProjects extends Fake implements TimeTrackingRepository {
  String? failure;
  List<TimesheetProjectOption> projects = const [
    TimesheetProjectOption(
      id: 'p2',
      name: 'Сделка с активами',
      clientName: 'Альфа Групп',
      clientId: 'a',
    ),
    TimesheetProjectOption(
      id: 'p1',
      name: 'Аудит договоров',
      clientName: 'Бета Банк',
      clientId: 'b',
    ),
  ];

  @override
  Future<Either<Failure, List<TimesheetProjectOption>>> loadTimesheetProjects({
    required int authUserId,
    bool includeClosed = true,
  }) async => failure == null ? Right(projects) : Left(ServerFailure(failure!));
}
