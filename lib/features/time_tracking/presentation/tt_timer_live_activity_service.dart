import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../domain/entities/time_entry.dart';
import 'tt_global_timer_controller.dart';

class TtTimerLiveActivityService with WidgetsBindingObserver {
  TtTimerLiveActivityService(this._timer);

  static const channel = MethodChannel('kosta_legal/timer_activity');

  final TtGlobalTimerController _timer;

  bool _started = false;
  bool _primed = false;
  bool _dirty = false;
  bool _flushing = false;
  bool _applying = false;
  RunningTimer? _synced;

  static bool get _isIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  void start() {
    if (_started || !_isIos) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    channel.setMethodCallHandler(_onNativeCall);
    _timer.addListener(_onTimerChanged);
    if (_timer.isActive) unawaited(_flush());
  }

  void dispose() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    channel.setMethodCallHandler(null);
    _timer.removeListener(_onTimerChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _timer.isActive) {
      unawaited(_flush());
    }
  }

  Future<void> _onNativeCall(MethodCall call) async {
    if (call.method == 'actionsPending' && _timer.isActive) await _flush();
  }

  void _onTimerChanged() {
    if (_applying || (_primed && _timer.timer == _synced)) return;
    unawaited(_flush());
  }

  Future<void> _flush() async {
    _dirty = true;
    if (_flushing) return;
    _flushing = true;
    try {
      while (_dirty && _started) {
        _dirty = false;
        await _push();
      }
    } catch (error, stack) {
      debugPrint('Live Activity sync failed: $error\n$stack');
    } finally {
      _flushing = false;
    }
  }

  Future<void> _push() async {
    if (_timer.isActive) {
      _applying = true;
      try {
        await _applyPendingActions();
      } finally {
        _applying = false;
      }
      if (_dirty || !_started) return;
    }
    _primed = true;
    final current = _timer.timer;
    _synced = current;
    if (current == null) {
      await channel.invokeMethod<void>('end');
    } else {
      await channel.invokeMethod<void>('sync', _payload(current));
    }
  }

  Future<void> _applyPendingActions() async {
    final actions = await channel.invokeListMethod<Map<Object?, Object?>>(
      'takeActions',
    );
    for (final action in actions ?? const <Map<Object?, Object?>>[]) {
      final atMs = action['atMs'];
      if (atMs is! int || action['id'] != _timer.timer?.draftOrEntryId) {
        continue;
      }
      final at = DateTime.fromMillisecondsSinceEpoch(atMs);
      switch (action['type']) {
        case 'pause':
          await _timer.pause(at: at);
        case 'resume':
          await _timer.resume(at: at);
        case 'stop':
          await _timer.stop();
      }
    }
  }

  Map<String, Object> _payload(RunningTimer timer) {
    final title = timer.titleLine.trim();
    final subtitle = timer.subtitleLine.trim();
    return {
      'id': timer.draftOrEntryId,
      'title': title,
      'subtitle': subtitle == title ? '' : subtitle,
      'paused': timer.isPaused,
      'elapsedSeconds': timer.baseDurationSeconds,
      'startedAtMs': timer.startedAt
          .subtract(Duration(seconds: timer.baseDurationSeconds))
          .millisecondsSinceEpoch,
    };
  }
}
