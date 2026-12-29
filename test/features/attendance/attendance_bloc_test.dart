import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/attendance/domain/entities/attendance_row.dart';
import 'package:kosta_legal/features/attendance/domain/entities/attendance_status.dart';
import 'package:kosta_legal/features/attendance/domain/entities/daily_attendance_report.dart';
import 'package:kosta_legal/features/attendance/domain/entities/workday_settings.dart';
import 'package:kosta_legal/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:kosta_legal/features/attendance/domain/utils/attendance_logic.dart';
import 'package:kosta_legal/features/attendance/presentation/bloc/attendance_bloc.dart';
import 'package:kosta_legal/features/attendance/presentation/bloc/attendance_event.dart';
import 'package:kosta_legal/features/attendance/presentation/bloc/attendance_state.dart';

const day = '2026-01-02';

AttendanceRow row(
  String name, {
  String date = day,
  AttendanceStatus status = AttendanceStatus.presentOnTime,
  String? camera,
  int? appUserId,
  String? role,
  DateTime? first,
  DateTime? last,
}) => AttendanceRow(
  key: '$date|${camera ?? name}',
  date: date,
  name: name,
  status: status,
  cameraEmployeeNo: camera ?? 'cam-$name',
  appUserId: appUserId,
  role: role,
  firstTime: first,
  lastTime: last,
);

final lateRow = row(
  'Alice',
  status: AttendanceStatus.late,
  camera: 'cam-9',
  appUserId: 7,
  first: DateTime(2026, 1, 2, 9, 40),
  last: DateTime(2026, 1, 2, 18, 10),
);
final onTimeRow = row(
  'Bob',
  first: DateTime(2026, 1, 2, 8, 50),
  last: DateTime(2026, 1, 2, 17, 50),
);
final partnerRow = row(
  'Partner',
  role: 'Партнер',
  first: DateTime(2026, 1, 2, 9),
);

class FakeAttendance implements AttendanceRepository {
  int dailyCalls = 0;
  final periodCalls = <(String, String)>[];
  final rangeCalls = <(String, String?)>[];
  final uploads = <(String, String, String, int?, String, String)>[];
  WorkdaySettings settings = WorkdaySettings.defaults;
  Object? dailyError;
  Object? uploadError;
  List<AttendanceRow> rows = [onTimeRow, lateRow, partnerRow];
  List<AttendanceRow> periodRows = const [];
  List<AttendanceRecord> records = const [];
  Completer<void>? dailyGate;

  @override
  Future<AttendanceReport> fetchDailyReport(String day) async {
    dailyCalls++;
    await dailyGate?.future;
    if (dailyError case final error?) throw error;
    return AttendanceReport(
      dateFrom: day,
      dateTo: day,
      rows: [
        for (final r in rows)
          if (r.date == day) r,
      ],
      workdayStart: '09:00:00',
      lateThresholdMinutes: 15,
    );
  }

  @override
  Future<AttendanceReport> fetchPeriodReport({
    required String dateFrom,
    required String dateTo,
  }) async {
    periodCalls.add((dateFrom, dateTo));
    return AttendanceReport(
      dateFrom: dateFrom,
      dateTo: dateTo,
      rows: periodRows,
    );
  }

  @override
  Future<List<AttendanceRecord>> fetchRangeRecords({
    required String dateFrom,
    String? dateTo,
  }) async {
    rangeCalls.add((dateFrom, dateTo));
    return records;
  }

  @override
  Future<WorkdaySettings> fetchWorkdaySettings() async => settings;

  @override
  Future<WorkdaySettings> saveWorkdaySettings(WorkdaySettings settings) async =>
      this.settings = settings;

  @override
  Future<void> uploadExplanation({
    required String day,
    required String cameraEmployeeNo,
    required String status,
    int? appUserId,
    required String filePath,
    required String fileName,
  }) async {
    if (uploadError case final error?) throw error;
    uploads.add((day, cameraEmployeeNo, status, appUserId, filePath, fileName));
  }
}

Future<AttendanceState> settle(AttendanceBloc bloc) async {
  await pumpEventQueue();
  return bloc.state;
}

void main() {
  test('day: partners hidden, late first, counts by status', () async {
    final bloc = AttendanceBloc(repository: FakeAttendance(), today: () => day);
    addTearDown(bloc.close);
    bloc.add(const AttendanceStarted());
    final s = await settle(bloc);
    expect(s.load, AttendanceLoad.ready);
    expect(s.visibleRows.map((r) => r.name), ['Alice', 'Bob']);
    expect(s.counts[AttendanceStatus.late], 1);
    expect(s.counts[AttendanceStatus.presentOnTime], 1);
    expect(s.employees.map((e) => e.name), ['Alice', 'Bob']);

    bloc.add(
      const AttendanceStatusFilterChanged(AttendanceStatus.presentOnTime),
    );
    expect((await settle(bloc)).visibleRows.single.name, 'Bob');
    bloc.add(const AttendanceEmployeesChanged({'c:cam-9'}));
    final filtered = await settle(bloc);
    expect(filtered.visibleRows, isEmpty);
    expect(filtered.counts[AttendanceStatus.late], 1);
  });

  test('day without punches falls back to raw camera records', () async {
    final repo = FakeAttendance()
      ..rows = [row('Alice', camera: '0009', status: AttendanceStatus.absent)]
      ..records = [
        AttendanceRecord(
          cameraIp: '1',
          personId: '9',
          name: '',
          department: '',
          time: DateTime(2026, 1, 2, 9, 30),
          checkpoint: '',
        ),
        AttendanceRecord(
          cameraIp: '1',
          personId: '9',
          name: '',
          department: '',
          time: DateTime(2026, 1, 2, 18),
          checkpoint: '',
        ),
      ];
    final bloc = AttendanceBloc(repository: repo, today: () => day);
    addTearDown(bloc.close);
    bloc.add(const AttendanceStarted());
    final s = await settle(bloc);
    final alice = s.rows.single;
    expect(repo.rangeCalls.single, (day, day));
    expect(alice.status, AttendanceStatus.late);
    expect(formatAttendanceTime(alice.lastTime), '18:00');
  });

  test('period: summary per employee, weekends and future dropped', () async {
    final repo = FakeAttendance()
      ..periodRows = [
        row(
          'Alice',
          date: '2026-01-01',
          status: AttendanceStatus.late,
          first: DateTime(2026, 1, 1, 9, 30),
          last: DateTime(2026, 1, 1, 17, 30),
        ),
        row('Alice', date: day, status: AttendanceStatus.absent),
        row('Alice', date: '2026-01-03', status: AttendanceStatus.absent),
        row('Bob', date: '2026-01-05', status: AttendanceStatus.absent),
        row(
          'Bob',
          date: day,
          first: DateTime(2026, 1, 2, 9),
          last: DateTime(2026, 1, 2, 18),
        ),
      ];
    final bloc = AttendanceBloc(repository: repo, today: () => day);
    addTearDown(bloc.close);
    bloc.add(const AttendanceStarted());
    await settle(bloc);
    bloc.add(const AttendancePeriodChanged('2026-01-05', '2026-01-01'));
    final s = await settle(bloc);
    expect(repo.periodCalls.single, ('2026-01-01', '2026-01-05'));
    expect(s.isPeriod, isTrue);
    expect(s.showSummary, isTrue);
    expect(s.rows, hasLength(3));
    final people = summarizeByEmployee(s.visibleRows, DateTime(2026, 1, 2, 20));
    expect(people.first.name, 'Alice');
    expect(
      (people.first.late, people.first.absent, people.first.days),
      (1, 1, 2),
    );
    expect(formatWorked(people.first.worked), '8:00');
    expect(formatMinuteOfDay(people.first.avgArrival), '09:30');

    bloc.add(AttendanceEmployeeOpened(people.first.key));
    final opened = await settle(bloc);
    expect(opened.view, AttendanceView.days);
    expect(opened.showSummary, isFalse);
    expect(opened.visibleRows.map((r) => r.date), [day, '2026-01-01']);
  });

  test('week shift never goes past today; day select reloads', () async {
    final repo = FakeAttendance();
    final bloc = AttendanceBloc(repository: repo, today: () => day);
    addTearDown(bloc.close);
    bloc.add(const AttendanceStarted());
    await settle(bloc);
    bloc.add(const AttendanceWeekShifted(-1));
    expect((await settle(bloc)).dateFrom, '2025-12-26');
    bloc.add(const AttendanceWeekShifted(1));
    expect((await settle(bloc)).dateFrom, day);
    bloc.add(const AttendanceDaySelected('2025-12-31'));
    final s = await settle(bloc);
    expect(
      (s.dateFrom, s.dateTo, s.anchor),
      ('2025-12-31', '2025-12-31', '2025-12-31'),
    );
    expect(repo.dailyCalls, 4);
  });

  test('stale responses are ignored; failure keeps period', () async {
    final repo = FakeAttendance()..dailyGate = Completer<void>();
    final bloc = AttendanceBloc(repository: repo, today: () => day);
    addTearDown(bloc.close);
    bloc.add(const AttendanceStarted());
    await pumpEventQueue();
    bloc.add(const AttendancePeriodChanged('2026-01-01', day));
    await pumpEventQueue();
    repo.dailyGate!.complete();
    final s = await settle(bloc);
    expect(s.isPeriod, isTrue);
    expect(s.load, AttendanceLoad.ready);

    repo.dailyError = ServerException('down');
    bloc.add(const AttendanceDaySelected(day));
    final failed = await settle(bloc);
    expect(failed.load, AttendanceLoad.failure);
    expect(failed.error, contains('down'));
    expect(failed.dateFrom, day);
  });

  test('explanation upload reports result and reloads', () async {
    final repo = FakeAttendance()..uploadError = ServerException('rejected');
    final bloc = AttendanceBloc(repository: repo, today: () => day);
    addTearDown(bloc.close);
    bloc.add(const AttendanceStarted());
    await settle(bloc);
    const upload = AttendanceExplanationUploadRequested(
      rowKey: '$day|cam-9',
      filePath: 'p.png',
      fileName: 'scan.png',
    );
    bloc.add(upload);
    var s = await settle(bloc);
    expect(s.message, contains('rejected'));
    expect(s.uploadingKeys, isEmpty);

    repo.uploadError = null;
    final calls = repo.dailyCalls;
    bloc.add(upload);
    s = await settle(bloc);
    expect(repo.uploads.single, (day, 'cam-9', 'late', 7, 'p.png', 'scan.png'));
    expect(repo.dailyCalls, calls + 1);

    bloc.add(
      const AttendanceExplanationUploadRequested(
        rowKey: '$day|cam-Bob',
        filePath: 'p',
        fileName: 'n',
      ),
    );
    await settle(bloc);
    expect(repo.uploads, hasLength(1));
  });

  test('saving workday settings reloads the report', () async {
    final repo = FakeAttendance();
    final bloc = AttendanceBloc(repository: repo, today: () => day);
    addTearDown(bloc.close);
    bloc.add(const AttendanceStarted());
    await settle(bloc);
    const next = WorkdaySettings(startTime: '10:00', lateMinutes: 5);
    bloc.add(const AttendanceWorkdaySettingsSaved(next));
    final s = await settle(bloc);
    expect(s.settings, next);
    expect(s.message, isNull);
    expect(s.messageId, greaterThan(0));
    expect(repo.dailyCalls, 2);
  });

  test('quick periods', () {
    expect(AttendanceQuickPeriod.week.range('2026-12-10'), (
      '2026-12-07',
      '2026-12-13',
    ));
    expect(AttendanceQuickPeriod.month.range('2026-12-10'), (
      '2026-12-01',
      '2026-12-31',
    ));
    expect(AttendanceQuickPeriod.prevMonth.range('2026-01-10'), (
      '2025-12-01',
      '2025-12-31',
    ));
    expect(
      formatPeriodHeading('2026-12-01', '2026-12-31'),
      '1 дек. — 31 дек. 2026',
    );
    expect(formatDayHeading('2026-12-10'), 'Четверг, 10 декабря 2026');
  });
}
