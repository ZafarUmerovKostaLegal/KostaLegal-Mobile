import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_timer_live_activity_service.dart';
import 'package:kosta_legal/features/time_tracking/presentation/tt_timer_reminder_platform.dart';

void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  final project = read('ios/Runner.xcodeproj/project.pbxproj');

  String objectBlock(String header) {
    final start = project.indexOf('$header = {');
    expect(start, isNonNegative, reason: header);
    return project.substring(start, project.indexOf('\n\t\t};', start));
  }

  String targetBlock(String name) => RegExp(
    r'\n\t\t[0-9A-F]{24} /\* ' +
        name +
        r' \*/ = \{\n\t\t\tisa = PBXNativeTarget;.*?\n\t\t\};',
    dotAll: true,
  ).firstMatch(project)![0]!;

  String sourcesOf(String target) {
    final id = RegExp(
      r'([0-9A-F]{24}) /\* Sources \*/',
    ).firstMatch(targetBlock(target))![1]!;
    return objectBlock('$id /* Sources */');
  }

  test('the app declares Live Activities support', () {
    expect(
      read('ios/Runner/Info.plist'),
      matches(RegExp(r'<key>NSSupportsLiveActivities</key>\s*<true/>')),
    );
  });

  test('the app builds and embeds the widget extension', () {
    final app = targetBlock('Runner');
    final embedId = RegExp(
      r'([0-9A-F]{24}) /\* Embed Foundation Extensions \*/',
    ).firstMatch(app)![1]!;
    final embed = objectBlock('$embedId /* Embed Foundation Extensions */');
    expect(embed, contains('TimerActivity.appex'));
    expect(embed, contains('dstSubfolderSpec = 13;'));
    expect(app, contains('PBXTargetDependency'));
    expect(
      targetBlock('TimerActivity'),
      contains('com.apple.product-type.app-extension'),
    );
  });

  test('the extension id is nested in the app id', () {
    final ids = RegExp(
      r'PRODUCT_BUNDLE_IDENTIFIER = "?([\w.]+)"?;',
    ).allMatches(project).map((match) => match[1]!).toList();
    expect(ids.where((id) => id == 'com.kostalegal.tickets'), hasLength(3));
    expect(
      ids.where((id) => id == 'com.kostalegal.tickets.TimerActivity'),
      hasLength(3),
    );
  });

  test('both targets share the activity model and native tests are wired', () {
    expect(sourcesOf('Runner'), contains('TimerActivityShared.swift'));
    expect(sourcesOf('Runner'), contains('TimerActivityChannel.swift'));
    expect(sourcesOf('TimerActivity'), contains('TimerActivityShared.swift'));
    expect(sourcesOf('TimerActivity'), contains('TimerLiveActivity.swift'));
    expect(sourcesOf('RunnerTests'), contains('TimerActivityTests.swift'));
  });

  test('Swift cancels the same reminder that Dart schedules', () {
    expect(
      read('ios/TimerActivity/TimerActivityShared.swift'),
      contains(
        'identifier = "${FlutterTtTimerReminderPlatform.notificationId}"',
      ),
    );
  });

  test('Android can deliver the scheduled reminder', () {
    expect(
      read('android/app/src/main/AndroidManifest.xml'),
      contains(
        'com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver',
      ),
    );
  });

  test('Swift and Dart agree on the channel and its messages', () {
    final native = read('ios/Runner/TimerActivityChannel.swift');
    final shared = read('ios/TimerActivity/TimerActivityShared.swift');
    expect(native, contains('"${TtTimerLiveActivityService.channel.name}"'));
    for (final method in ['takeActions', 'sync', 'end', 'actionsPending']) {
      expect(native, contains('"$method"'));
    }
    for (final key in [
      'title',
      'subtitle',
      'paused',
      'elapsedSeconds',
      'startedAtMs',
    ]) {
      expect(shared, contains('arguments["$key"]'));
    }
    for (final action in ['pause', 'resume', 'stop']) {
      expect(shared, contains('case $action\n'));
    }
  });
}
