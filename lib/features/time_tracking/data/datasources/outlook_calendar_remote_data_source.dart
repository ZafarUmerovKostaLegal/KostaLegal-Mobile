import 'dart:convert';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/api_client.dart';
import '../../domain/entities/outlook_calendar_event.dart';

abstract class OutlookCalendarRemoteDataSource {
  Future<bool> getConnected();
  Future<String> getConnectUrl({bool forceConsent = false});
  Future<void> disconnect();
  Future<List<OutlookCalendarItem>> listCalendars();
  Future<List<OutlookCalendarEvent>> listEvents({
    required String startIso,
    required String endIso,
    String? calendarId,
  });
}

class OutlookCalendarRemoteDataSourceImpl
    implements OutlookCalendarRemoteDataSource {
  OutlookCalendarRemoteDataSourceImpl({required ApiClient apiClient})
    : _api = apiClient;

  final ApiClient _api;
  static const _base = '/api/v1/todos/calendar';

  @override
  Future<bool> getConnected() async {
    final res = await _api.get('$_base/status', allowErrorStatuses: {403, 503});
    if (res.statusCode >= 400) return false;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map) return false;
    return decoded['connected'] == true;
  }

  @override
  Future<String> getConnectUrl({bool forceConsent = false}) async {
    final qs = forceConsent ? '?force_consent=true' : '';
    final res = await _api.get('$_base/connect$qs');
    final decoded = jsonDecode(res.body);
    if (decoded is Map && decoded['url'] is String) {
      final url = (decoded['url'] as String).trim();
      if (url.isNotEmpty) return url;
    }
    throw const ServerException('Сервер не вернул URL подключения Outlook');
  }

  @override
  Future<void> disconnect() async {
    await _api.delete('$_base/disconnect');
  }

  @override
  Future<List<OutlookCalendarItem>> listCalendars() async {
    final res = await _api.get(
      '$_base/calendars',
      allowErrorStatuses: {403, 503},
    );
    if (res.statusCode == 403 || res.statusCode == 503) {
      throw const ServerException('Календарь не подключён');
    }
    final decoded = jsonDecode(res.body);
    final list = decoded is List
        ? decoded
        : (decoded is Map && decoded['value'] is List)
        ? decoded['value'] as List
        : const [];
    return list
        .whereType<Map>()
        .map((e) {
          final m = Map<String, dynamic>.from(e);
          final id = '${m['id'] ?? ''}'.trim();
          final name = '${m['name'] ?? ''}'.trim();
          return OutlookCalendarItem(id: id, name: name.isEmpty ? id : name);
        })
        .where((c) => c.id.isNotEmpty)
        .toList();
  }

  @override
  Future<List<OutlookCalendarEvent>> listEvents({
    required String startIso,
    required String endIso,
    String? calendarId,
  }) async {
    final qs = <String, String>{'start': startIso, 'end': endIso};
    final cid = calendarId?.trim() ?? '';
    if (cid.isNotEmpty && cid != 'default') {
      qs['calendar_id'] = cid;
    }
    final res = await _api.get(
      '$_base/events',
      queryParameters: qs,
      allowErrorStatuses: {403, 503},
    );
    if (res.statusCode == 403 || res.statusCode == 503) {
      throw const ServerException('Календарь не подключён');
    }
    final decoded = jsonDecode(res.body);
    final list = decoded is List
        ? decoded
        : (decoded is Map &&
              (decoded['value'] is List ||
                  decoded['events'] is List ||
                  decoded['data'] is List))
        ? (decoded['value'] as List? ??
              decoded['events'] as List? ??
              decoded['data'] as List)
        : const [];
    return list
        .whereType<Map>()
        .map((e) => _parseEvent(Map<String, dynamic>.from(e)))
        .where((e) => e.id.isNotEmpty)
        .toList();
  }

  OutlookCalendarEvent _parseEvent(Map<String, dynamic> m) {
    final start = _dateBlock(m['start']);
    final end = _dateBlock(m['end']);
    final startDate = _str(start?['date']);
    final isAllDay =
        m['isAllDay'] == true ||
        m['is_all_day'] == true ||
        (startDate != null && startDate.isNotEmpty);
    return OutlookCalendarEvent(
      id: '${m['id'] ?? ''}'.trim(),
      subject: _str(m['subject']),
      isAllDay: isAllDay,
      startDateTime: _str(start?['dateTime'] ?? start?['date_time']),
      startDate: startDate,
      startTimeZone: _str(start?['timeZone'] ?? start?['time_zone']),
      endDateTime: _str(end?['dateTime'] ?? end?['date_time']),
      endDate: _str(end?['date']),
      endTimeZone: _str(end?['timeZone'] ?? end?['time_zone']),
      calendarId: _str(m['calendarId'] ?? m['calendar_id']),
    );
  }

  static Map<String, dynamic>? _dateBlock(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String) {
      final s = raw.trim();
      if (s.isEmpty) return null;
      if (s.length == 10 && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) {
        return {'date': s};
      }
      return {'dateTime': s};
    }
    return null;
  }

  static String? _str(dynamic v) {
    if (v == null) return null;
    final s = '$v'.trim();
    return s.isEmpty ? null : s;
  }
}
