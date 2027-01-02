import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/time_tracking/domain/entities/time_entry.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/time_tracking_repository.dart';
import 'package:kosta_legal/features/time_tracking/domain/usecases/time_tracking_usecases.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_global_timer_controller.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_timer_reminder_platform.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_timer_reminder_service.dart';

class _Repo implements TimeTrackingRepository {
  RunningTimer? stored;

  @override
  Future<RunningTimer?> readRunningTimer(int authUserId) async => stored;

  @override
  Future<void> saveRunningTimer(int authUserId, RunningTimer timer) async {
    stored = timer;
  }

  @override
  Future<void> clearRunningTimer(int authUserId) async => stored = null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Platform implements TtTimerReminderPlatform {
  DateTime? pending;
  String? body;
  int scheduled = 0;
  int cancelled = 0;
  bool fail = false;

  @override
  Future<void> schedule({
    required DateTime at,
    required String title,
    required String body,
  }) async {
    if (fail) throw PlatformException(code: 'failed');
    scheduled += 1;
    pending = at;
    this.body = body;
  }

  @override
  Future<void> cancel() async {
    cancelled += 1;
    pending = null;
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final begin = DateTime(2026, 3, 9, 12);

  late DateTime now;
  late _Repo repo;
  late _Platform platform;
  late TtGlobalTimerController controller;
  late TtTimerReminderService service;

  setUp(() {
    now = begin;
    repo = _Repo();
    platform = _Platform();
    controller = TtGlobalTimerController(
      repository: repo,
      persistTimerStop: PersistTimerStop(repo),
      now: () => now,
    );
    service = TtTimerReminderService(controller, platform, now: () => now);
  });

  tearDown(() {
    service.dispose();
    controller.dispose();
  });

  Future<void> move(AppLifecycleState state) async {
    service.didChangeAppLifecycleState(state);
    await pumpEventQueue();
  }

  Future<void> openWithTimer() async {
    service.start();
    await move(AppLifecycleState.resumed);
    await controller.bindUser(7);
    await controller.start(workDate: '2026-03-09', projectName: 'Проект');
    await pumpEventQueue();
  }

  test('reminds five minutes after closing with a running timer', () async {
    await openWithTimer();
    expect(platform.scheduled, 0);
    now = begin.add(const Duration(minutes: 20));
    await move(AppLifecycleState.inactive);
    await move(AppLifecycleState.hidden);
    await move(AppLifecycleState.paused);
    await move(AppLifecycleState.detached);
    expect(platform.scheduled, 1);
    expect(platform.pending, begin.add(const Duration(minutes: 25)));
    expect(platform.body, contains('Проект'));
  });

  test('returning to the app cancels and the next close reschedules', () async {
    await openWithTimer();
    await move(AppLifecycleState.paused);
    await move(AppLifecycleState.resumed);
    expect(platform.pending, isNull);
    now = begin.add(const Duration(minutes: 3));
    await move(AppLifecycleState.paused);
    expect(platform.pending, begin.add(const Duration(minutes: 8)));
  });

  test('a paused timer or no timer gives no reminder', () async {
    await openWithTimer();
    await controller.pause();
    await move(AppLifecycleState.paused);
    expect(platform.scheduled, 0);
    await move(AppLifecycleState.resumed);
    await controller.bindUser(null);
    await move(AppLifecycleState.paused);
    expect(platform.scheduled, 0);
  });

  test('pausing and resuming from the island updates the reminder', () async {
    await openWithTimer();
    await move(AppLifecycleState.paused);
    await controller.pause();
    await pumpEventQueue();
    expect(platform.pending, isNull);
    now = begin.add(const Duration(minutes: 10));
    await controller.resume();
    await pumpEventQueue();
    expect(platform.pending, begin.add(const Duration(minutes: 15)));
  });

  test('signing out while closed cancels the reminder', () async {
    await openWithTimer();
    await move(AppLifecycleState.paused);
    await controller.bindUser(null);
    await pumpEventQueue();
    expect(platform.pending, isNull);
  });

  test('a platform failure does not break later reminders', () async {
    await openWithTimer();
    platform.fail = true;
    await move(AppLifecycleState.paused);
    platform.fail = false;
    await move(AppLifecycleState.resumed);
    await move(AppLifecycleState.paused);
    expect(platform.pending, isNotNull);
  });

  test('does nothing after dispose', () async {
    await openWithTimer();
    service.dispose();
    await controller.pause();
    await pumpEventQueue();
    expect(platform.cancelled, 1);
  });

  for (final target in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('hands the exact moment to ${target.name}', () async {
      debugDefaultTargetPlatformOverride = target;
      if (target == TargetPlatform.android) {
        AndroidFlutterLocalNotificationsPlugin.registerWith();
      } else {
        IOSFlutterLocalNotificationsPlugin.registerWith();
      }
      const channel = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final calls = <MethodCall>[];
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return null;
      });
      addTearDown(() {
        binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      });
      final at = DateTime.now().add(const Duration(minutes: 5));
      final reminder = FlutterTtTimerReminderPlatform();
      await reminder.schedule(at: at, title: 'Таймер', body: 'Текст');
      await reminder.cancel();

      final args = calls.first.arguments as Map<Object?, Object?>;
      expect(calls.first.method, 'zonedSchedule');
      expect(args['id'], FlutterTtTimerReminderPlatform.notificationId);
      expect(args['timeZoneName'], 'Etc/UTC');
      final sent = DateTime.parse('${args['scheduledDateTime']}Z');
      expect(sent.difference(at).inSeconds.abs(), lessThanOrEqualTo(1));
      expect(calls.last.method, 'cancel');
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
