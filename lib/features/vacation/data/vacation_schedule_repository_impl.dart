import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/network/api_client.dart';
import '../domain/entities/vacation_schedule_models.dart';
import '../domain/repositories/vacation_schedule_repository.dart';
import '../domain/utils/vacation_staff.dart';
import 'vacation_parsers.dart';

const _base = '/api/v1/vacations/schedule';
const _tracking = '/api/v1/time-tracking';
const _patience = Duration(seconds: 30);

class VacationScheduleRepositoryImpl implements VacationScheduleRepository {
  VacationScheduleRepositoryImpl({required ApiClient apiClient})
    : _api = apiClient;

  final ApiClient _api;

  Object? _decode(http.Response response) {
    final body = utf8.decode(response.bodyBytes);
    return body.trim().isEmpty ? null : jsonDecode(body);
  }

  Future<Object?> _json(String path, [Map<String, String>? query]) async =>
      _decode(await _api.get(path, queryParameters: query, timeout: _patience));

  @override
  Future<List<VacationTeam>> teams() async =>
      parseVacationTeams(await _json('$_tracking/teams'));

  @override
  Future<List<VacationTeam>> myTeams() async =>
      parseVacationTeams(await _json('$_tracking/teams/mine'));

  @override
  Future<List<SchedulePerson>> people(int year) async =>
      parseSchedulePeople(await _json('$_base/employees', {'year': '$year'}));

  @override
  Future<void> sync(int year) =>
      _api.send('POST', '$_base/employees/sync?year=$year', timeout: _patience);

  @override
  Future<RosterHidden> hidden() async =>
      parseRosterHidden(await _json('$_base/roster-hidden'));

  @override
  Future<RosterHidden> setHidden(
    SchedulePerson person, {
    required bool hidden,
  }) async => parseRosterHidden(
    _decode(
      await _api.patch(
        '$_base/roster-hidden',
        body: {
          if (person.authUserId case final userId?)
            'authUserId': userId
          else
            'employeeId': person.id,
          'hidden': hidden,
        },
      ),
    ),
  );

  @override
  Future<List<StaffOption>> staff(
    int year, {
    required bool withAccounts,
    required int selfId,
  }) async {
    Object? failure;
    final (tracked, scheduled) = await (
      _json('$_tracking/users').then<List<StaffOption>>(
        (raw) =>
            parseTrackedStaff(raw, withAccounts: withAccounts, selfId: selfId),
        onError: (Object error) {
          failure = error;
          return const <StaffOption>[];
        },
      ),
      people(year).catchError((_) => const <SchedulePerson>[]),
    ).wait;
    final merged = mergeStaff(tracked, scheduled);
    if (merged.isEmpty && failure != null) throw failure!;
    return merged;
  }

  @override
  Future<List<StaffOption>> linkOptions() async =>
      parseLinkOptions(await _json('/api/v1/contacts/colleagues'));

  @override
  Future<PersonSchedule> person(int id, int year) async =>
      parsePersonSchedule(
        await _json('$_base/employees/$id', {'year': '$year'}),
      ) ??
      (throw const FormatException('Неверный ответ карточки сотрудника'));

  @override
  Future<List<ManualEntry>> entries(int personId, int year) async =>
      parseManualEntries(
        await _json('$_base/manual-entries', {
          'year': '$year',
          'employeeId': '$personId',
        }),
      );

  @override
  Future<void> removeDay(int id) => _api.delete('$_base/absence-days/$id');

  @override
  Future<void> removePerson(int id) => _api.delete('$_base/employees/$id');

  @override
  Future<void> link(int personId, StaffOption? user) => _api.patch(
    '$_base/employees/$personId',
    body: {'auth_user_id': user?.userId, 'email': user?.email},
  );

  @override
  Future<Uint8List> entryFile(int entryId, int fileId) async =>
      (await _api.getBinary(
        '$_base/manual-entries/$entryId/documents/$fileId/download',
      )).bodyBytes;

  @override
  Future<void> removeEntryFile(int entryId, int fileId) =>
      _api.delete('$_base/manual-entries/$entryId/documents/$fileId');

  @override
  Future<void> removeEntry(int entryId) =>
      _api.delete('$_base/manual-entries/$entryId');

  String _application(int personId, int requestId) =>
      '$_base/employees/$personId/leave-requests/$requestId';

  @override
  Future<Uint8List> application(int personId, int requestId) async =>
      (await _api.getBinary(
        '${_application(personId, requestId)}/pdf',
      )).bodyBytes;

  @override
  Future<LeaveDocument?> uploadSigned(
    int personId,
    int requestId, {
    required String path,
    required String name,
  }) async => parseLeaveDocument(
    _decode(
      await _api.multipart(
        'POST',
        '${_application(personId, requestId)}/signed-pdf',
        fields: const {},
        files: [(field: 'file', path: path, name: name)],
        timeout: const Duration(minutes: 3),
      ),
    ),
  );
}
