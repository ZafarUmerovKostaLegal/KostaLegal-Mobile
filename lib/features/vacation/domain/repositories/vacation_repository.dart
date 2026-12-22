import '../entities/vacation_models.dart';

enum LeaveScope { mine, toDecide }

abstract class VacationRepository {
  Future<List<LeaveKind>> fetchKinds();

  Future<LeaveBalance> fetchBalance(int year);

  Future<List<VacationPartner>> fetchPartners();

  Future<List<LeaveRequest>> fetchRequests(LeaveScope scope);

  Future<LeaveBadge> fetchBadge();

  Future<List<AbsenceDay>> fetchAbsenceDays(int year);

  Future<LeaveRequest> create(LeaveRequestDraft draft);

  Future<LeaveRequest> approve(int id, {String? reason});

  Future<LeaveRequest> decline(int id, {String? reason});

  Future<LeaveRequest> withdraw(int id, {String? reason});

  Future<LeaveRequest> cancel(int id, {String? reason});
}
