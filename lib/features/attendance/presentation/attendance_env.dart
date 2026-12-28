import '../../../core/files/file_device.dart';
import '../domain/repositories/attendance_exporter.dart';
import '../domain/repositories/camera_repository.dart';

class AttendanceEnv {
  const AttendanceEnv({
    required this.cameras,
    required this.exporter,
    this.device = const PlatformFileDevice(),
  });

  final CameraRepository cameras;
  final AttendanceExporter exporter;
  final FileDevice device;
}
