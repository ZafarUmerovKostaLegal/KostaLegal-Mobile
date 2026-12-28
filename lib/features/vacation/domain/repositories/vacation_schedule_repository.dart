import 'dart:typed_data';

import '../entities/vacation_schedule_models.dart';

abstract class VacationScheduleRepository {
  Future<List<VacationTeam>> teams();

  Future<List<VacationTeam>> myTeams();

  Future<List<SchedulePerson>> people(int year);

  Future<void> sync(int year);

  Future<RosterHidden> hidden();

  Future<RosterHidden> setHidden(SchedulePerson person, {required bool hidden});

  Future<List<StaffOption>> staff(
    int year, {
    required bool withAccounts,
    required int selfId,
  });

  Future<List<StaffOption>> linkOptions();

  Future<PersonSchedule> person(int id, int year);

  Future<List<ManualEntry>> entries(int personId, int year);

  Future<void> removeDay(int id);

  Future<void> removePerson(int id);

  Future<void> link(int personId, StaffOption? user);

  Future<Uint8List> entryFile(int entryId, int fileId);

  Future<void> removeEntryFile(int entryId, int fileId);

  Future<void> removeEntry(int entryId);

  Future<Uint8List> application(int personId, int requestId);

  Future<LeaveDocument?> uploadSigned(
    int personId,
    int requestId, {
    required String path,
    required String name,
  });
}
