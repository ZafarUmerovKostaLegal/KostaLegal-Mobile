import 'dart:typed_data';

import '../../admin/domain/admin_models.dart';
import '../../vacation/domain/entities/vacation_models.dart';
import 'hr_models.dart';

abstract class HrRepository {
  Future<List<AdminUser>> people();

  Future<Map<int, String>> photoVersions();
  Future<Uint8List> photo(int userId, String version);
  Future<PersonnelFile> uploadPhoto(int userId, Uint8List jpeg);

  Future<List<PersonnelFile>> files(int userId);
  Future<void> upload(int userId, DossierSlot slot, HrUpload file);
  Future<HrContent> content(PersonnelFile file);
  Future<void> delete(PersonnelFile file);

  Future<List<LeaveRequest>> leaveRequests(int userId);
  Future<HrContent> leaveApplication(LeaveRequest request);

  Future<ScheduleEmployee?> scheduleEmployee(int userId, int year);
  Future<List<AbsenceDay>> absences(int employeeId, int year);
  Future<List<BasisDocument>> basisDocuments(int employeeId, int year);
  Future<HrContent> basisContent(BasisDocument document);
}
