import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/error/exceptions.dart';
import '../domain/entities/time_entry.dart';
import '../domain/repositories/time_tracking_repository.dart';
import '../domain/usecases/time_tracking_usecases.dart';

class TtGlobalTimerController extends ChangeNotifier {
  TtGlobalTimerController({
    required TimeTrackingRepository repository,
    required PersistTimerStop persistTimerStop,
    DateTime Function()? now,
  }) : _repository = repository,
       _persistTimerStop = persistTimerStop,
       _now = now ?? DateTime.now;

  final TimeTrackingRepository _repository;
  final PersistTimerStop _persistTimerStop;
  final DateTime Function() _now;

  int? _userId;
  RunningTimer? _timer;
  int _elapsedSeconds = 0;
  bool _busy = false;
  String? _lastError;
  Timer? _ticker;

  RunningTimer? get timer => _timer;
  int get elapsedSeconds => _elapsedSeconds;
  bool get isActive => _timer != null;
  bool get isPaused => _timer?.isPaused == true;
  bool get isRunning => _timer != null && !(_timer!.isPaused);
  bool get busy => _busy;
  String? get lastError => _lastError;

  VoidCallback? onStopped;

  Future<void> bindUser(int? userId) async {
    if (_userId == userId) return;
    _ticker?.cancel();
    _ticker = null;
    _userId = userId;
    _timer = null;
    _elapsedSeconds = 0;
    _lastError = null;
    if (userId == null) {
      notifyListeners();
      return;
    }
    try {
      final restored = await _repository.readRunningTimer(userId);
      _timer = restored;
      _elapsedSeconds = restored?.elapsedSeconds(_now()) ?? 0;
      _syncTicker();
    } catch (error) {
      _lastError = userErrorText(error);
    }
    notifyListeners();
  }

  Future<void> ensureUser(int userId) async {
    if (_userId == userId) return;
    await bindUser(userId);
  }

  Future<bool> start({
    required String workDate,
    String? projectId,
    String? projectName,
    String? taskId,
    String? description,
    bool isBillable = true,
    String? entryId,
    int baseDurationSeconds = 0,
  }) async {
    final userId = _userId;
    if (userId == null) {
      _lastError = 'Пользователь не авторизован для таймера';
      notifyListeners();
      return false;
    }
    if (_timer != null) {
      _lastError = 'Таймер уже запущен';
      notifyListeners();
      return false;
    }

    final now = _now();
    final timer = RunningTimer(
      draftOrEntryId: entryId ?? 'te_${now.millisecondsSinceEpoch}',
      startedAt: now,
      workDate: workDate,
      baseDurationSeconds: baseDurationSeconds,
      projectId: projectId,
      projectName: projectName,
      taskId: taskId,
      description: description,
      isBillable: isBillable,
    );
    try {
      await _repository.saveRunningTimer(userId, timer);
    } catch (error) {
      _lastError = userErrorText(error);
      notifyListeners();
      return false;
    }
    _timer = timer;
    _elapsedSeconds = timer.elapsedSeconds(now);
    _lastError = null;
    _syncTicker();
    notifyListeners();
    return true;
  }

  Future<void> pause({DateTime? at}) async {
    final userId = _userId;
    final current = _timer;
    if (userId == null || current == null || current.isPaused) return;
    if (_busy) return;
    final now = _actionTime(current, at);
    final paused = current.copyWith(
      isPaused: true,
      baseDurationSeconds: current.elapsedSeconds(now),
      startedAt: now,
    );
    try {
      await _repository.saveRunningTimer(userId, paused);
    } catch (error) {
      _lastError = userErrorText(error);
      notifyListeners();
      return;
    }
    _timer = paused;
    _elapsedSeconds = paused.baseDurationSeconds;
    _lastError = null;
    _syncTicker();
    notifyListeners();
  }

  Future<void> resume({DateTime? at}) async {
    final userId = _userId;
    final current = _timer;
    if (userId == null || current == null || !current.isPaused) return;
    if (_busy) return;
    final now = _actionTime(current, at);
    final resumed = current.copyWith(isPaused: false, startedAt: now);
    try {
      await _repository.saveRunningTimer(userId, resumed);
    } catch (error) {
      _lastError = userErrorText(error);
      notifyListeners();
      return;
    }
    _timer = resumed;
    _elapsedSeconds = resumed.elapsedSeconds(_now());
    _lastError = null;
    _syncTicker();
    notifyListeners();
  }

  Future<TimeEntry?> stop() async {
    final userId = _userId;
    final current = _timer;
    if (userId == null || current == null || _busy) return null;

    _busy = true;
    _lastError = null;
    notifyListeners();
    _ticker?.cancel();
    _ticker = null;

    try {
      final result = await _persistTimerStop(
        PersistTimerStopParams(
          authUserId: userId,
          timer: current,
          stoppedAt: _now(),
        ),
      );
      final entry = result.fold<TimeEntry?>(
        (failure) {
          _lastError = failure.message;
          _syncTicker();
          return null;
        },
        (value) {
          _timer = null;
          _elapsedSeconds = 0;
          onStopped?.call();
          return value;
        },
      );
      return entry;
    } catch (error) {
      _lastError = userErrorText(error);
      _syncTicker();
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  DateTime _actionTime(RunningTimer current, DateTime? at) {
    final now = _now();
    if (at == null || at.isAfter(now)) return now;
    return at.isBefore(current.startedAt) ? current.startedAt : at;
  }

  void clearError() {
    if (_lastError == null) return;
    _lastError = null;
    notifyListeners();
  }

  void _syncTicker() {
    final timer = _timer;
    if (timer == null || timer.isPaused) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    if (_ticker?.isActive == true) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = _timer;
      if (current == null || current.isPaused) {
        _ticker?.cancel();
        _ticker = null;
        return;
      }
      _elapsedSeconds = current.elapsedSeconds(_now());
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
