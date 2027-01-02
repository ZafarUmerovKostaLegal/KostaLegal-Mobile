import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'tt_global_timer_controller.dart';
import 'tt_timer_reminder_platform.dart';

class TtTimerReminderService with WidgetsBindingObserver {
  TtTimerReminderService(
    this._timer,
    this._platform, {
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const delay = Duration(minutes: 5);

  final TtGlobalTimerController _timer;
  final TtTimerReminderPlatform _platform;
  final DateTime Function() _now;

  bool _started = false;
  bool _closed = true;
  bool _scheduled = false;
  Future<void> _queue = Future.value();

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _timer.addListener(_sync);
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _onOpened();
    }
  }

  void dispose() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    _timer.removeListener(_sync);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _onOpened();
    } else {
      _closed = true;
      _sync();
    }
  }

  void _onOpened() {
    _closed = false;
    _scheduled = false;
    _enqueue(_platform.cancel);
  }

  void _sync() {
    final needed = _closed && _timer.isRunning;
    if (needed == _scheduled) return;
    _scheduled = needed;
    if (!needed) {
      _enqueue(_platform.cancel);
      return;
    }
    final at = _now().add(delay);
    final title = _timer.timer!.titleLine;
    _enqueue(
      () => _platform.schedule(
        at: at,
        title: 'Таймер запущен',
        body:
            '$title — время продолжает считаться. '
            'Если работа закончена, остановите таймер.',
      ),
    );
  }

  void _enqueue(Future<void> Function() action) {
    _queue = _queue.then((_) => action()).catchError((
      Object error,
      StackTrace stack,
    ) {
      debugPrint('Timer reminder failed: $error\n$stack');
    });
  }
}
