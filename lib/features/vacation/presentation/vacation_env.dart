import '../../../core/files/file_device.dart';
import '../../attendance/domain/repositories/attendance_markers_repository.dart';
import '../domain/repositories/vacation_repository.dart';
import '../domain/repositories/vacation_schedule_repository.dart';

class VacationEnv {
  const VacationEnv({
    required this.repository,
    required this.schedule,
    required this.attendance,
    this.device = const PlatformFileDevice(),
  });

  final VacationRepository repository;
  final VacationScheduleRepository schedule;
  final AttendanceMarkersRepository attendance;
  final FileDevice device;
}
