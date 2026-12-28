import '../entities/camera_data.dart';

abstract class CameraRepository {
  Future<CameraStatus> status();

  Future<void> reload({required String dateFrom, required String dateTo});

  Future<CameraImport> importCsv({required String path, required String name});
}
