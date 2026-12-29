import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/error/exceptions.dart';
import '../domain/entities/outlook_calendar_event.dart';
import '../domain/repositories/outlook_calendar_repository.dart';
import '../domain/timesheet_dates.dart';

class TtOutlookCalendarController extends ChangeNotifier {
  TtOutlookCalendarController({required OutlookCalendarRepository remote})
    : _remote = remote;

  final OutlookCalendarRepository _remote;

  bool _connected = false;
  bool _loading = false;
  String? _error;
  List<OutlookCalendarEvent> _events = const [];
  Map<String, List<OutlookCalendarEvent>> _byDay = const {};
  DateTime? _loadedMonth;
  int _request = 0;

  bool get connected => _connected;
  bool get loading => _loading;
  String? get error => _error;
  List<OutlookCalendarEvent> get events => _events;
  Map<String, List<OutlookCalendarEvent>> get eventsByDay => _byDay;

  List<OutlookCalendarEvent> eventsForDay(DateTime day) =>
      _byDay[TimesheetDates.ymd(day)] ?? const [];

  Future<void> refreshForMonth(DateTime anchor) async {
    final month = DateTime(anchor.year, anchor.month, 1);
    final request = ++_request;
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final connected = await _remote.getConnected();
      if (request != _request) return;
      _connected = connected;
      if (!connected) {
        _events = const [];
        _byDay = const {};
        _loadedMonth = month;
        _loading = false;
        notifyListeners();
        return;
      }

      final start = DateTime(month.year, month.month, 1);
      final end = DateTime(month.year, month.month + 1, 0, 23, 59, 59, 999);
      final startIso = start.toUtc().toIso8601String();
      final endIso = end.toUtc().toIso8601String();

      final sourceIds = <String>['default'];
      try {
        final calendars = await _remote.listCalendars();
        for (final c in calendars) {
          final id = c.id.trim();
          if (id.isNotEmpty && id != 'default' && !sourceIds.contains(id)) {
            sourceIds.add(id);
          }
        }
      } catch (_) {}
      if (request != _request) return;

      final merged = <OutlookCalendarEvent>[];
      final seen = <String>{};
      var failed = 0;
      final batches = await Future.wait(
        sourceIds.map((sourceId) async {
          try {
            final batch = await _remote.listEvents(
              startIso: startIso,
              endIso: endIso,
              calendarId: sourceId,
            );
            return (sourceId: sourceId, batch: batch, ok: true);
          } catch (_) {
            return (
              sourceId: sourceId,
              batch: const <OutlookCalendarEvent>[],
              ok: false,
            );
          }
        }),
      );
      if (request != _request) return;
      for (final result in batches) {
        if (!result.ok) {
          failed += 1;
          continue;
        }
        for (final ev in result.batch) {
          final key = '${result.sourceId}::${ev.id}';
          if (!seen.add(key)) continue;
          merged.add(ev);
        }
      }
      if (request != _request) return;

      merged.sort(
        (a, b) => OutlookCalendarHelpers.startMs(
          a,
        ).compareTo(OutlookCalendarHelpers.startMs(b)),
      );

      final days = <DateTime>[
        for (
          var d = start;
          !d.isAfter(DateTime(month.year, month.month + 1, 0));
          d = TimesheetDates.addDays(d, 1)
        )
          d,
      ];
      final lead = start.weekday - 1;
      final gridStart = TimesheetDates.addDays(start, -lead);
      final gridDays = [
        for (var i = 0; i < 42; i++) TimesheetDates.addDays(gridStart, i),
      ];

      _events = merged;
      _byDay = OutlookCalendarHelpers.indexByDays(merged, {
        ...days,
        ...gridDays,
      });
      _loadedMonth = month;
      _loading = false;
      if (failed > 0 && merged.isEmpty) {
        _error = 'Не удалось загрузить события Outlook';
      } else {
        _error = null;
      }
      notifyListeners();
    } catch (e) {
      if (request != _request) return;
      _loading = false;
      _error = userErrorText(e);
      final msg = '$e'.toLowerCase();
      if (msg.contains('не подключ') || msg.contains('not connected')) {
        _connected = false;
        _events = const [];
        _byDay = const {};
        _loadedMonth = null;
      }
      notifyListeners();
    }
  }

  Future<void> ensureLoaded(DateTime anchor, {bool force = false}) async {
    final month = DateTime(anchor.year, anchor.month, 1);
    if (!force &&
        _loadedMonth?.year == month.year &&
        _loadedMonth?.month == month.month &&
        !_loading) {
      return;
    }
    await refreshForMonth(anchor);
  }

  Future<void> refreshAfterResume(DateTime anchor) async {
    _loadedMonth = null;
    await refreshForMonth(anchor);
  }

  Future<bool> connect() async {
    try {
      final url = await _remote.getConnectUrl();
      final uri = Uri.parse(url);
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (ok) {
        _loadedMonth = null;
      }
      return ok;
    } catch (e) {
      _error = userErrorText(e);
      notifyListeners();
      return false;
    }
  }

  Future<void> disconnect() async {
    try {
      await _remote.disconnect();
      _connected = false;
      _events = const [];
      _byDay = const {};
      _loadedMonth = null;
      notifyListeners();
    } catch (e) {
      _error = userErrorText(e);
      notifyListeners();
    }
  }
}
