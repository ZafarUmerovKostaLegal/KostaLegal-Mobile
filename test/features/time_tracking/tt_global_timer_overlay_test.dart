import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/timesheet_project_option.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/tt_catalog.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/time_tracking_repository.dart';
import 'package:kosta_legal/features/time_tracking/domain/usecases/time_tracking_usecases.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_global_timer_controller.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_timer_overlay_prefs.dart';
import 'package:kosta_legal/features/time_tracking/presentation/widgets/tt_global_timer_bar.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryTimerRepo implements TimeTrackingRepository {
  RunningTimer? stored;

  @override
  Future<RunningTimer?> readRunningTimer(int authUserId) async => stored;

  @override
  Future<void> saveRunningTimer(int authUserId, RunningTimer timer) async {
    stored = timer;
  }

  @override
  Future<void> clearRunningTimer(int authUserId) async {
    stored = null;
  }

  @override
  Future<Either<Failure, TimeEntry>> createEntry({
    required int authUserId,
    required CreateTimeEntryParams params,
  }) => Future.value(Left(ServerFailure('unused')));

  @override
  Future<Either<Failure, void>> deleteEntry({
    required int authUserId,
    required String entryId,
  }) => Future.value(const Right(null));

  @override
  Future<Either<Failure, DateTime?>> grantEditUnlock({
    required int authUserId,
    required String workDate,
  }) => Future.value(const Right(null));

  @override
  Future<Either<Failure, List<TimeEntry>>> listEntries({
    required int authUserId,
    required String from,
    required String to,
  }) => Future.value(const Right([]));

  @override
  Future<Either<Failure, List<TtTask>>> listProjectTasks({
    required String clientId,
    required String projectId,
  }) => Future.value(const Right([]));

  @override
  Future<Either<Failure, List<WeeklySubmission>>> listWeeklySubmissions({
    required int authUserId,
    String? from,
    String? to,
  }) => Future.value(const Right([]));

  @override
  Future<Either<Failure, List<TimesheetProjectOption>>> loadTimesheetProjects({
    required int authUserId,
    bool includeClosed = true,
  }) => Future.value(const Right([]));

  @override
  Future<Either<Failure, TimeEntry>> patchEntry({
    required int authUserId,
    required PatchTimeEntryParams params,
  }) => Future.value(Left(ServerFailure('unused')));

  @override
  Future<Either<Failure, WeeklySubmission>> submitWeekly({
    required int authUserId,
    String? workDate,
  }) => Future.value(Left(ServerFailure('unused')));
}

class _UnusedPersist extends PersistTimerStop {
  _UnusedPersist() : super(_MemoryTimerRepo());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TtGlobalTimerController controller;
  late TtTimerOverlayPrefs prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final shared = await SharedPreferences.getInstance();
    prefs = TtTimerOverlayPrefs(shared);
    controller = TtGlobalTimerController(
      repository: _MemoryTimerRepo(),
      persistTimerStop: _UnusedPersist(),
      now: () => DateTime.utc(2026, 3, 9, 12),
    );
    await controller.bindUser(7);
  });

  Future<void> pumpOverlay(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() async {
      await controller.bindUser(null);
      controller.dispose();
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: controller),
          Provider.value(value: prefs),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: Colors.white),
                TtGlobalTimerOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('expanded overlay lays out without exceptions on phone width', (
    tester,
  ) async {
    await pumpOverlay(tester);
    final ok = await controller.start(
      workDate: '2026-03-09',
      projectName: 'Very long project name for overflow check',
      description: 'Long task title that should ellipsize cleanly',
    );
    expect(ok, isTrue);

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);
    expect(find.textContaining(':'), findsWidgets);

    await controller.bindUser(null);
  });

  testWidgets('collapsed overlay lays out without exceptions', (tester) async {
    await prefs.save(collapsed: true);
    await pumpOverlay(tester, size: const Size(360, 740));

    final ok = await controller.start(workDate: '2026-03-09');
    expect(ok, isTrue);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);

    await controller.bindUser(null);
  });

  testWidgets('narrow width does not overflow', (tester) async {
    await pumpOverlay(tester, size: const Size(280, 640));
    final ok = await controller.start(
      workDate: '2026-03-09',
      projectName: 'Project',
      description: 'Task',
    );
    expect(ok, isTrue);

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(tester.takeException(), isNull);

    await controller.bindUser(null);
  });
}
