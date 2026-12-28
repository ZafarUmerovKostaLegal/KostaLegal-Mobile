import 'dart:async';
import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/calendar_reminders.dart';
import '../../domain/entities/outlook_calendar_event.dart';
import '../../domain/repositories/outlook_calendar_repository.dart';
import '../../domain/timesheet_dates.dart';

class CalendarReminderCubit extends Cubit<List<CalendarReminder>> {
  CalendarReminderCubit({
    required OutlookCalendarRepository calendar,
    required ReminderMarksRepository marks,
    DateTime Function()? now,
  }) : _calendar = calendar,
       _store = marks,
       _now = now ?? DateTime.now,
       super(const []);

  static const _firstDelay = Duration(seconds: 3);
  static const _tickEvery = Duration(minutes: 1);
  static const _pollEvery = Duration(minutes: 5);
  static const _maxBackoff = Duration(minutes: 15);

  final OutlookCalendarRepository _calendar;
  final ReminderMarksRepository _store;
  final DateTime Function() _now;

  List<OutlookCalendarEvent> _events = const [];
  ReminderMarks? _marks;
  Timer? _timer;
  DateTime? _nextPoll;
  int _errors = 0;
  int _session = 0;
  bool _active = false;

  ReminderMarks get _current {
    final now = _now();
    return _marks =
        (_marks ?? _store.load() ?? ReminderMarks(day: TimesheetDates.ymd(now)))
            .forDay(now);
  }

  void start() {
    if (_active) return;
    _active = true;
    _session++;
    _schedule(_firstDelay);
  }

  void pause() => _timer?.cancel();

  void resume() {
    if (!_active) return;
    _nextPoll = null;
    _schedule(const Duration(milliseconds: 250));
  }

  void stop() {
    _active = false;
    _session++;
    _timer?.cancel();
    _events = const [];
    _nextPoll = null;
    _errors = 0;
    if (!isClosed) emit(const []);
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () async {
      final session = _session;
      await tick();
      if (_active && session == _session && !(_timer?.isActive ?? false)) {
        _schedule(_tickEvery);
      }
    });
  }

  Future<void> tick() async {
    final due = _nextPoll;
    if (due == null || !_now().isBefore(due)) await _poll();
    if (_active) _rebuild();
  }

  Future<void> _poll() async {
    final session = _session;
    _nextPoll = _now().add(_pollEvery);
    try {
      final events = await _fetch();
      if (session != _session || isClosed) return;
      _events = events;
      _errors = 0;
    } catch (_) {
      if (session != _session || isClosed) return;
      _errors++;
      final minutes = _pollEvery.inMinutes * pow(2, min(_errors, 4)).toInt();
      _nextPoll = _now().add(
        Duration(minutes: min(minutes, _maxBackoff.inMinutes)),
      );
    }
  }

  Future<List<OutlookCalendarEvent>> _fetch() async {
    if (!await _calendar.getConnected()) return const [];
    final start = TimesheetDates.dateOnly(_now());
    return _calendar.listEvents(
      startIso: start.toUtc().toIso8601String(),
      endIso: TimesheetDates.addDays(start, 2).toUtc().toIso8601String(),
    );
  }

  void _rebuild() {
    if (isClosed) return;
    emit(buildCalendarReminders(_events, now: _now(), marks: _current));
  }

  void _mark(ReminderMarks marks) {
    _marks = marks;
    unawaited(_store.save(marks));
    _rebuild();
  }

  void dismiss(String id) => _mark(_current.dismiss([id]));

  void dismissAll() => _mark(_current.dismiss([for (final r in state) r.id]));

  void snooze(String id, int minutes) =>
      _mark(_current.snooze(id, _now().add(Duration(minutes: minutes))));

  @override
  Future<void> close() {
    _active = false;
    _session++;
    _timer?.cancel();
    return super.close();
  }
}
