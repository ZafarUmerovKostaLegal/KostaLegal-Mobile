import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/error/failures.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/time_tracking_repository.dart';
import 'package:kosta_legal/features/time_tracking/domain/usecases/time_tracking_usecases.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_global_timer_controller.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_timer_live_activity_service.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_timer_pip_service.dart';

class _Repo implements TimeTrackingRepository {
  RunningTimer? stored;
  bool failPatch = false;
  final saved = <int?>[];

  @override
  Future<Either<Failure, TimeEntry>> patchEntry({
    required int authUserId,
    required PatchTimeEntryParams params,
  }) async {
    saved.add(params.durationSeconds);
    if (failPatch) return Left(ServerFailure('нет сети'));
    return Right(
      TimeEntry(
        id: params.entryId,
        authUserId: authUserId,
        isBillable: true,
        workDate: '2026-03-09',
        durationSeconds: params.durationSeconds ?? 0,
      ),
    );
  }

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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = TtTimerLiveActivityService.channel;
  final begin = DateTime(2026, 3, 9, 12);

  late DateTime now;
  late _Repo repo;
  late TtGlobalTimerController controller;
  late TtTimerLiveActivityService service;
  late List<MethodCall> calls;
  late List<Map<String, Object>> pending;

  Map<Object?, Object?> lastSync() =>
      calls.lastWhere((call) => call.method == 'sync').arguments
          as Map<Object?, Object?>;

  int count(String method) =>
      calls.where((call) => call.method == method).length;

  Map<String, Object> action(String id, String type, {int after = 0}) => {
    'id': id,
    'type': type,
    'atMs': begin.add(Duration(seconds: after)).millisecondsSinceEpoch,
  };

  Future<void> notifyNative() =>
      binding.defaultBinaryMessenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('actionsPending')),
        (_) {},
      );

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    now = begin;
    repo = _Repo();
    calls = [];
    pending = [];
    controller = TtGlobalTimerController(
      repository: repo,
      persistTimerStop: PersistTimerStop(repo),
      now: () => now,
    );
    service = TtTimerLiveActivityService(controller);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      if (call.method != 'takeActions') return null;
      final taken = pending;
      pending = [];
      return taken;
    });
  });

  tearDown(() {
    service.dispose();
    controller.dispose();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  Future<void> startTimer({int base = 0}) async {
    service.start();
    await controller.bindUser(7);
    await controller.start(
      workDate: '2026-03-09',
      projectName: 'Проект',
      entryId: 'e1',
      baseDurationSeconds: base,
    );
    await pumpEventQueue();
  }

  test('shows a started timer with its accumulated time', () async {
    await startTimer(base: 60);
    expect(lastSync(), {
      'id': 'e1',
      'title': 'Проект',
      'subtitle': '',
      'paused': false,
      'elapsedSeconds': 60,
      'startedAtMs': begin
          .subtract(const Duration(seconds: 60))
          .millisecondsSinceEpoch,
    });
  });

  test('does nothing outside iOS', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await startTimer();
    expect(calls, isEmpty);
  });

  test('does not resend an unchanged timer', () async {
    await startTimer();
    final before = count('sync');
    controller.notifyListeners();
    await pumpEventQueue();
    expect(count('sync'), before);
  });

  test('pauses at the moment the island button was pressed', () async {
    await startTimer();
    now = begin.add(const Duration(seconds: 100));
    pending = [action('e1', 'pause', after: 40)];
    await notifyNative();
    await pumpEventQueue();
    expect(controller.isPaused, isTrue);
    expect(controller.elapsedSeconds, 40);
    expect(repo.stored?.baseDurationSeconds, 40);
    expect(lastSync()['paused'], isTrue);
  });

  test('applies presses made while the app was terminated', () async {
    repo.stored = RunningTimer(
      draftOrEntryId: 'e1',
      startedAt: begin,
      workDate: '2026-03-09',
    );
    now = begin.add(const Duration(seconds: 100));
    pending = [
      action('e1', 'pause', after: 30),
      action('e1', 'resume', after: 80),
    ];
    service.start();
    await notifyNative();
    await pumpEventQueue();
    expect(calls, isEmpty);

    await controller.bindUser(7);
    await pumpEventQueue();
    expect(controller.isRunning, isTrue);
    expect(controller.elapsedSeconds, 50);
  });

  test('stop saves the time of the press and ends the activity', () async {
    await startTimer();
    now = begin.add(const Duration(seconds: 200));
    pending = [
      action('e1', 'pause', after: 120),
      action('e1', 'stop', after: 120),
    ];
    await notifyNative();
    await pumpEventQueue();
    expect(repo.saved, [120]);
    expect(controller.isActive, isFalse);
    expect(calls.last.method, 'end');
  });

  test('a failed stop keeps the timer paused', () async {
    repo.failPatch = true;
    await startTimer();
    now = begin.add(const Duration(seconds: 200));
    pending = [
      action('e1', 'pause', after: 120),
      action('e1', 'stop', after: 120),
    ];
    await notifyNative();
    await pumpEventQueue();
    expect(controller.isPaused, isTrue);
    expect(controller.elapsedSeconds, 120);
    expect(lastSync()['paused'], isTrue);
  });

  test('ignores presses that belong to another timer', () async {
    await startTimer();
    pending = [action('other', 'pause')];
    await notifyNative();
    await pumpEventQueue();
    expect(controller.isRunning, isTrue);
  });

  test('restores the activity when the app is resumed', () async {
    await startTimer();
    final before = count('sync');
    service.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(count('sync'), before + 1);
  });

  test('ends the activity on sign out', () async {
    await startTimer();
    await controller.bindUser(null);
    await pumpEventQueue();
    expect(calls.last.method, 'end');
  });

  test('ends a leftover activity when no timer was restored', () async {
    service.start();
    await controller.bindUser(7);
    await pumpEventQueue();
    expect(calls.single.method, 'end');
  });

  test('shows the task as the title and the project below it', () async {
    service.start();
    await controller.bindUser(7);
    await controller.start(
      workDate: '2026-03-09',
      projectName: 'Проект',
      description: 'Договор',
      entryId: 'e1',
    );
    await pumpEventQueue();
    expect(lastSync()['title'], 'Договор');
    expect(lastSync()['subtitle'], 'Проект');
  });

  test('pause and resume inside the app reach the island', () async {
    await startTimer();
    now = begin.add(const Duration(seconds: 30));
    await controller.pause();
    await pumpEventQueue();
    expect(lastSync()['paused'], isTrue);
    expect(lastSync()['elapsedSeconds'], 30);

    now = begin.add(const Duration(seconds: 90));
    await controller.resume();
    await pumpEventQueue();
    expect(lastSync()['paused'], isFalse);
    expect(
      lastSync()['startedAtMs'],
      begin.add(const Duration(seconds: 60)).millisecondsSinceEpoch,
    );
  });

  test('resumes at the moment the island button was pressed', () async {
    await startTimer();
    now = begin.add(const Duration(seconds: 30));
    await controller.pause();
    await pumpEventQueue();
    now = begin.add(const Duration(seconds: 100));
    pending = [action('e1', 'resume', after: 80)];
    await notifyNative();
    await pumpEventQueue();
    expect(controller.isRunning, isTrue);
    expect(controller.elapsedSeconds, 50);
    expect(lastSync()['paused'], isFalse);
  });

  test('a press during an unfinished sync is not lost', () async {
    await startTimer();
    now = begin.add(const Duration(seconds: 30));
    await controller.pause();
    now = begin.add(const Duration(seconds: 100));
    pending = [action('e1', 'resume', after: 80)];
    await notifyNative();
    await pumpEventQueue();
    expect(pending, isEmpty);
    expect(controller.isRunning, isTrue);
    expect(controller.elapsedSeconds, 50);
    expect(lastSync()['paused'], isFalse);
  });

  test('a press dated in the future counts as now', () async {
    await startTimer();
    now = begin.add(const Duration(seconds: 20));
    pending = [action('e1', 'pause', after: 500)];
    await notifyNative();
    await pumpEventQueue();
    expect(controller.elapsedSeconds, 20);
  });

  test('skips malformed presses and applies the valid one', () async {
    await startTimer();
    now = begin.add(const Duration(seconds: 50));
    pending = [
      {'id': 'e1', 'type': 'pause'},
      action('e1', 'unknown', after: 10),
      action('e1', 'pause', after: 40),
    ];
    await notifyNative();
    await pumpEventQueue();
    expect(controller.isPaused, isTrue);
    expect(controller.elapsedSeconds, 40);
  });

  test('a native failure keeps the timer and recovers on resume', () async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      throw PlatformException(code: 'failed');
    });
    await startTimer();
    expect(controller.isRunning, isTrue);
    expect(calls, isEmpty);

    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return null;
    });
    service.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(lastSync()['id'], 'e1');
  });

  test('sends nothing after dispose', () async {
    await startTimer();
    final before = calls.length;
    service.dispose();
    await controller.pause();
    await pumpEventQueue();
    expect(calls.length, before);
  });

  test('the picture in picture face never covers the app on iOS', () async {
    await startTimer();
    final pip = TtTimerPipService(controller);
    await pip.start();
    pip.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(pip.isActive, isFalse);
    pip.dispose();
  });
}
