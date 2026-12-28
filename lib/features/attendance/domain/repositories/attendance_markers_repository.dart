import '../entities/attendance_marker.dart';
import '../entities/workday_settings.dart';

abstract class AttendanceMarkersRepository {
  Future<List<AttendanceMarker>> markers({
    required String dateFrom,
    required String dateTo,
    int? userId,
  });

  Future<WorkdaySettings> workday();
}
