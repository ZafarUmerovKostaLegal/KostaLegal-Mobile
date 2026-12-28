import 'dart:typed_data';

import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_schedule_models.dart';
import 'package:kosta_legal/features/vacation/domain/repositories/vacation_repository.dart';
import 'package:kosta_legal/features/vacation/domain/repositories/vacation_schedule_repository.dart';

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
  int? filedByUserId,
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
  filedByUserId: filedByUserId,
  filedByName: filedByUserId == null ? null : 'Filer',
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
  List<LeaveRequest> all = [];
  Object? failAll;
  Object? failDelete;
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
  Future<LeaveBalance> fetchBalance(int year, {int? employeeUserId}) async {
    calls.add(
      'balance:$year${employeeUserId == null ? '' : ':$employeeUserId'}',
    );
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
    if (scope == LeaveScope.all) {
      if (failAll != null) throw failAll!;
      return all;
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
      employeeUserId: draft.employeeUserId ?? 10,
      employeeName: draft.employeeName ?? 'Ivan Petrov',
      filedByUserId: draft.employeeUserId == null ? null : 20,
    );
    mine = [created, ...mine];
    return created;
  }

  LeaveRequest _set(int id, LeaveStatus status) {
    LeaveRequest? found;
    for (final r in [...mine, ...inbox, ...all]) {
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
    all = [for (final x in all) x.id == id ? updated : x];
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

  @override
  Future<void> delete(int id) async {
    if (failDelete != null) throw failDelete!;
    calls.add('delete:$id');
    mine = [
      for (final x in mine)
        if (x.id != id) x,
    ];
    inbox = [
      for (final x in inbox)
        if (x.id != id) x,
    ];
    all = [
      for (final x in all)
        if (x.id != id) x,
    ];
  }

  @override
  Future<Uint8List> application(int id) async {
    calls.add('pdf:$id');
    return pdfBytes;
  }
}

final pdfBytes = Uint8List.fromList('%PDF-1.4'.codeUnits);

const officeManager = VacationViewer(
  id: 30,
  email: 'office@kostalegal.com',
  name: 'Office',
  role: 'Офис менеджер',
);

const litigation = VacationTeam(
  id: 'lit',
  name: 'Litigation',
  memberIds: {20, 10, 11},
);

class FakeVacationScheduleRepository implements VacationScheduleRepository {
  final calls = <String>[];
  List<VacationTeam> teamList = const [litigation];
  List<SchedulePerson> peopleList = const [
    SchedulePerson(id: 1, name: 'Ivan Petrov', authUserId: 10),
    SchedulePerson(id: 2, name: 'Anna Smirnova', authUserId: 11),
    SchedulePerson(id: 3, name: 'Технический сотрудник'),
  ];
  List<StaffOption> staffList = const [
    StaffOption(userId: 11, name: 'Anna Smirnova', position: 'Юрист'),
    StaffOption(userId: 12, name: 'Boris Lee'),
  ];
  RosterHidden roster = const RosterHidden();
  PersonSchedule card = const PersonSchedule(
    person: SchedulePerson(id: 2, name: 'Anna Smirnova', authUserId: 11),
    days: [
      PersonDay(
        id: 51,
        date: '2027-03-01',
        kind: 'annual_vacation',
        kindCode: 1,
      ),
      PersonDay(id: 52, date: '2027-04-05', kind: 'sick_leave', kindCode: 2),
    ],
    documents: [
      LeaveDocument(
        requestId: 7,
        from: '2027-03-01',
        to: '2027-03-14',
        kind: 'annual_vacation',
      ),
    ],
  );
  List<ManualEntry> entryList = const [
    ManualEntry(
      id: 61,
      title: 'Больничный',
      from: '2027-04-05',
      to: '2027-04-05',
      author: 'Office',
      files: [EntryFile(id: 71, name: 'spravka.pdf')],
    ),
  ];
  Object? failTeams;
  Object? failPeople;
  Object? failSync;
  Object? failStaff;
  Object? failWrite;
  Object? failCard;

  void _write(String call) {
    if (failWrite != null) throw failWrite!;
    calls.add(call);
  }

  @override
  Future<List<VacationTeam>> teams() async {
    calls.add('teams');
    if (failTeams != null) throw failTeams!;
    return teamList;
  }

  @override
  Future<List<VacationTeam>> myTeams() async {
    calls.add('myTeams');
    return teamList;
  }

  @override
  Future<List<SchedulePerson>> people(int year) async {
    calls.add('people:$year');
    if (failPeople != null) throw failPeople!;
    return peopleList;
  }

  @override
  Future<void> sync(int year) async {
    calls.add('sync:$year');
    if (failSync != null) throw failSync!;
  }

  @override
  Future<RosterHidden> hidden() async => roster;

  @override
  Future<RosterHidden> setHidden(
    SchedulePerson person, {
    required bool hidden,
  }) async {
    _write('hidden:${person.id}:$hidden');
    final ids = {...roster.userIds};
    hidden ? ids.add(person.authUserId!) : ids.remove(person.authUserId);
    return roster = RosterHidden(userIds: ids);
  }

  @override
  Future<List<StaffOption>> staff(
    int year, {
    required bool withAccounts,
    required int selfId,
  }) async {
    calls.add('staff:$year:$withAccounts:$selfId');
    if (failStaff != null) throw failStaff!;
    return staffList;
  }

  @override
  Future<List<StaffOption>> linkOptions() async => staffList;

  @override
  Future<PersonSchedule> person(int id, int year) async {
    calls.add('person:$id:$year');
    if (failCard != null) throw failCard!;
    return card;
  }

  @override
  Future<List<ManualEntry>> entries(int personId, int year) async => entryList;

  @override
  Future<void> removeDay(int id) async => _write('day:$id');

  @override
  Future<void> removePerson(int id) async => _write('remove:$id');

  @override
  Future<void> link(int personId, StaffOption? user) async =>
      _write('link:$personId:${user?.userId}');

  @override
  Future<Uint8List> entryFile(int entryId, int fileId) async {
    calls.add('file:$entryId:$fileId');
    return pdfBytes;
  }

  @override
  Future<void> removeEntryFile(int entryId, int fileId) async =>
      _write('removeFile:$entryId:$fileId');

  @override
  Future<void> removeEntry(int entryId) async => _write('removeEntry:$entryId');

  @override
  Future<Uint8List> application(int personId, int requestId) async {
    calls.add('application:$personId:$requestId');
    return pdfBytes;
  }

  @override
  Future<LeaveDocument?> uploadSigned(
    int personId,
    int requestId, {
    required String path,
    required String name,
  }) async {
    _write('upload:$personId:$requestId:$name');
    return const LeaveDocument(
      requestId: 7,
      from: '2027-03-01',
      to: '2027-03-14',
      kind: 'annual_vacation',
      signed: true,
      signedBy: 'Office',
    );
  }
}
