import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/time_tracking/domain/timesheet_dates.dart';
import 'package:kosta_legal/features/time_tracking/domain/usecases/time_tracking_usecases.dart';
import 'package:kosta_legal/features/time_tracking/domain/usecases/timesheet_workflow.dart';
import 'package:kosta_legal/features/time_tracking/domain/weekly_reporting_lock.dart';

import 'fake_time_tracking_repository.dart';

void main() {
  test('the Friday report closes Monday at exactly 12:00 Tashkent', () {
    const friday = '2024-03-01';
    final closes = DateTime.utc(2024, 3, 4, 7);
    expect(WeeklyReportingLock.reportingWeekBounds(friday), (
      weekStart: '2024-02-24',
      weekEnd: friday,
    ));
    expect(WeeklyReportingLock.reportingWeekCloseInstantUtc(friday), closes);
    expect(
      WeeklyReportingLock.isWorkDateInClosedReportingPeriod(
        friday,
        closes.subtract(const Duration(milliseconds: 1)),
      ),
      isFalse,
    );
    expect(
      WeeklyReportingLock.isWorkDateInClosedReportingPeriod(friday, closes),
      isTrue,
    );
  });

  test('Saturday in Tashkent changes reporting week at Friday 19:00 UTC', () {
    final boundary = DateTime.utc(2024, 3, 1, 19);
    expect(
      WeeklyReportingLock.localTodayYmdInSubmitTz(boundary.toLocal()),
      '2024-03-02',
    );
    expect(
      TimesheetWorkflow.isLocked(
        '2024-03-01',
        now: boundary,
        weekSubmitted: true,
      ),
      isTrue,
    );
    expect(
      TimesheetWorkflow.isLocked(
        '2024-03-02',
        now: boundary,
        weekSubmitted: true,
      ),
      isFalse,
    );
    expect(
      WeeklyReportingLock.isWorkDateInClosedReportingPeriod(
        '2024-02-30',
        DateTime.utc(2026),
      ),
      isFalse,
    );
  });

  test('week and month navigation cross year and leap-day boundaries', () {
    expect(
      TimesheetDates.ymd(TimesheetDates.startOfWeek(DateTime(2023, 1, 1))),
      '2022-12-26',
    );
    expect(
      TimesheetDates.ymd(TimesheetDates.endOfWeek(DateTime(2023, 1, 1))),
      '2023-01-01',
    );
    expect(
      TimesheetDates.shift(DateTime(2024, 2, 28), TimesheetViewMode.day, 1),
      DateTime(2024, 2, 29),
    );
    expect(
      TimesheetDates.shift(
        DateTime(2023, 12, 31),
        TimesheetViewMode.calendar,
        1,
      ),
      DateTime(2024),
    );
  });

  test(
    'calendar loads a leap month independently of reporting-week bounds',
    () async {
      final repo = FakeTimeTrackingRepository();
      final workflow = TimesheetWorkflow(repo, LoadTimesheetEntries(repo));
      await workflow.load(
        TimesheetLoadParams(
          authUserId: 7,
          anchorDate: DateTime(2024, 2, 29),
          viewMode: TimesheetViewMode.calendar,
        ),
        now: DateTime.utc(2024, 3, 2),
      );
      expect(repo.entryRequests.single, (
        userId: 7,
        from: '2024-02-01',
        to: '2024-02-29',
      ));
      expect(repo.reportingRequests.single, (
        userId: 7,
        from: '2024-02-24',
        to: '2024-03-01',
      ));
    },
  );

  test(
    'a status failure keeps a known submission and surfaces the error',
    () async {
      final repo = FakeTimeTrackingRepository()
        ..weeklyLoadFailure = const NetworkFailure('unavailable');
      final workflow = TimesheetWorkflow(repo, LoadTimesheetEntries(repo));
      final result = await workflow.load(
        TimesheetLoadParams(
          authUserId: 7,
          anchorDate: DateTime(2024, 2, 29),
          viewMode: TimesheetViewMode.week,
        ),
        now: DateTime.utc(2024, 3, 2),
        lastKnownSubmission: true,
      );
      final period = result.getOrElse(
        () => throw StateError('Expected entries'),
      );
      expect(period.weekSubmitted, isTrue);
      expect(period.periodLocked, isTrue);
      expect(period.statusFailure?.message, 'unavailable');
      expect(repo.entryRequests.single, (
        userId: 7,
        from: '2024-02-26',
        to: '2024-03-03',
      ));
    },
  );
}
