import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/domain/repositories/vacation_repository.dart';

const employee = VacationViewer(
  id: 10,
  email: 'emp@kostalegal.com',
  name: 'Ivan Petrov',
  role: 'Юрист',
);

const partner = VacationViewer(
  id: 20,
  email: 'partner@kostalegal.com',
  name: 'Olga Partner',
  role: 'Партнер',
);

LeaveRequest leave({
  int id = 1,
  LeaveStatus status = LeaveStatus.pending,
  String kind = 'annual_vacation',
  int kindCode = 1,
  int employeeUserId = 10,
  String employeeName = 'Ivan Petrov',
  int partnerUserId = 20,
  String partnerName = 'Olga Partner',
  String partnerEmail = 'partner@kostalegal.com',
  String from = '2027-03-01',
  String to = '2027-03-14',
  DateTime? createdAt,
}) => LeaveRequest(
  id: id,
  status: status,
  kind: kind,
  kindCode: kindCode,
  employeeUserId: employeeUserId,
  employeeName: employeeName,
  partnerUserId: partnerUserId,
  partnerName: partnerName,
  partnerEmail: partnerEmail,
  dateFrom: from,
  dateTo: to,
  daysCount: 14,
  createdAt: createdAt,
);

const balance = LeaveBalance(
  year: 2027,
  entitledDays: 21,
  usedDays: 0,
  pendingDays: 0,
  remainingDays: 21,
  continuousSatisfied: false,
  flexibleDaysRemaining: 7,
);

class FakeVacationRepository implements VacationRepository {
  List<LeaveRequest> mine = [];
  List<LeaveRequest> inbox = [];
  List<AbsenceDay> absences = [];
  LeaveBalance balanceValue = balance;
  List<VacationPartner> partners = const [
    VacationPartner(userId: 20, name: 'Olga Partner'),
  ];
  Object? failMine;
  final calls = <String>[];
  LeaveRequestDraft? lastDraft;

  @override
  Future<List<LeaveKind>> fetchKinds() async => const [];

  @override
  Future<LeaveBalance> fetchBalance(int year) async {
    calls.add('balance:$year');
    return balanceValue;
  }

  @override
  Future<List<VacationPartner>> fetchPartners() async => partners;

  @override
  Future<List<LeaveRequest>> fetchRequests(LeaveScope scope) async {
    calls.add('requests:${scope.name}');
    if (scope == LeaveScope.mine) {
      if (failMine != null) throw failMine!;
      return mine;
    }
    return inbox;
  }

  @override
  Future<LeaveBadge> fetchBadge() async => const LeaveBadge();

  @override
  Future<List<AbsenceDay>> fetchAbsenceDays(int year) async {
    calls.add('absences:$year');
    return absences;
  }

  @override
  Future<LeaveRequest> create(LeaveRequestDraft draft) async {
    lastDraft = draft;
    final created = leave(
      id: 99,
      from: draft.dateFrom,
      to: draft.dateTo,
      kind: draft.kind,
    );
    mine = [created, ...mine];
    return created;
  }

  LeaveRequest _set(int id, LeaveStatus status) {
    LeaveRequest? found;
    for (final r in [...mine, ...inbox]) {
      if (r.id == id) found = r;
    }
    final r = found!;
    final updated = leave(
      id: r.id,
      status: status,
      employeeUserId: r.employeeUserId ?? 0,
      employeeName: r.employeeName,
      from: r.dateFrom,
      to: r.dateTo,
    );
    mine = [for (final x in mine) x.id == id ? updated : x];
    inbox = [for (final x in inbox) x.id == id ? updated : x];
    return updated;
  }

  @override
  Future<LeaveRequest> approve(int id, {String? reason}) async {
    calls.add('approve:$id:${reason ?? ''}');
    return _set(id, LeaveStatus.pendingFinal);
  }

  @override
  Future<LeaveRequest> decline(int id, {String? reason}) async {
    calls.add('decline:$id:${reason ?? ''}');
    return _set(id, LeaveStatus.declined);
  }

  @override
  Future<LeaveRequest> withdraw(int id, {String? reason}) async {
    calls.add('withdraw:$id');
    return _set(id, LeaveStatus.cancelled);
  }

  @override
  Future<LeaveRequest> cancel(int id, {String? reason}) async {
    calls.add('cancel:$id');
    return _set(id, LeaveStatus.cancelled);
  }
}
