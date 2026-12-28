import 'package:flutter/foundation.dart';

import '../domain/entities/outlook_calendar_event.dart';

class OutlookTimeRequest extends ChangeNotifier {
  OutlookCalendarEvent? _pending;

  bool get hasPending => _pending != null;

  void queue(OutlookCalendarEvent event) {
    _pending = event;
    notifyListeners();
  }

  OutlookCalendarEvent? take() {
    final event = _pending;
    _pending = null;
    return event;
  }

  void clear() => _pending = null;
}
