import '../entities/outlook_calendar_event.dart';

abstract interface class OutlookCalendarRepository {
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
