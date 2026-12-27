import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../../admin/data/admin_parsers.dart';
import '../../admin/domain/admin_models.dart';
import '../../file_manager/data/file_uploads_impl.dart';
import '../../file_manager/domain/file_logic.dart';
import '../../vacation/data/vacation_parsers.dart';
import '../../vacation/domain/entities/vacation_models.dart';
import '../domain/hr_models.dart';
import '../domain/hr_repository.dart';
import 'hr_parsers.dart';

const _personnel = '/api/v1/hr/personnel';
const _vacations = '/api/v1/vacations';
const _schedule = '$_vacations/schedule';
const _patience = Duration(seconds: 30);
const _uploadPatience = Duration(minutes: 3);

class HrRepositoryImpl implements HrRepository {
  HrRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Object? _decode(http.Response response) {
    final body = utf8.decode(response.bodyBytes);
    return body.trim().isEmpty ? null : jsonDecode(body);
  }

  Future<Object?> _json(String path, [Map<String, String>? query]) async =>
      _decode(await _api.get(path, queryParameters: query, timeout: _patience));

  Future<Uint8List> _bytes(String path) async =>
      (await _api.getBinary(path)).bodyBytes;

  String _file(PersonnelFile file) =>
      '$_personnel/${file.userId}/files/${Uri.encodeComponent(file.id)}';

  @override
  Future<List<AdminUser>> people() async => parseUsersPage(
    await _json('/api/v1/users', {'include_archived': 'false'}),
  ).items;

  @override
  Future<Map<int, String>> photoVersions() async =>
      parsePhotoVersions(await _json('$_personnel/photos'));

  @override
  Future<Uint8List> photo(int userId, String version) => _bytes(
    '$_personnel/$userId/photo?v=${Uri.encodeQueryComponent(version)}',
  );

  Future<http.Response> _send(
    String path,
    Map<String, String> fields,
    String name,
    String type,
    Uint8List bytes,
  ) => _api.multipart(
    'POST',
    path,
    fields: fields,
    contents: [(field: 'file', name: name, type: type, bytes: bytes)],
    timeout: _uploadPatience,
  );

  @override
  Future<PersonnelFile> uploadPhoto(int userId, Uint8List jpeg) async {
    final response = await _send(
      '$_personnel/$userId/photo',
      const {},
      'photo.jpg',
      'image/jpeg',
      jpeg,
    );
    return parsePersonnelFile(_decode(response)) ??
        (throw const ServerException('Сервер не вернул сохранённое фото'));
  }

  @override
  Future<List<PersonnelFile>> files(int userId) async => [
    for (final file in parsePersonnelFiles(
      await _json('$_personnel/$userId/files'),
    ))
      if (file.userId == userId) file,
  ];

  @override
  Future<void> upload(int userId, DossierSlot slot, HrUpload file) async {
    final Uint8List bytes;
    try {
      bytes = await File(file.path).readAsBytes();
    } on FileSystemException {
      throw ServerException('Не удалось прочитать файл «${file.name}»');
    }
    await _send(
      '$_personnel/$userId/files',
      {'slot': slot.id},
      file.name,
      fileTypes[fileExtension(file.name)] ?? 'application/octet-stream',
      bytes,
    );
  }

  @override
  Future<HrContent> content(PersonnelFile file) async =>
      (name: file.name, bytes: await _bytes(_file(file)));

  @override
  Future<void> delete(PersonnelFile file) => _api.delete(_file(file));

  @override
  Future<List<LeaveRequest>> leaveRequests(int userId) async => [
    for (final request in parseLeaveRequests(
      await _json('$_vacations/leave-requests', {
        'scope': 'all',
        'status': 'any',
      }),
    ))
      if (request.employeeUserId == userId) request,
  ];

  @override
  Future<HrContent> leaveApplication(LeaveRequest request) async => (
    name: 'Заявление на отпуск ${request.id}.pdf',
    bytes: await _bytes('$_vacations/leave-requests/${request.id}/pdf'),
  );

  @override
  Future<ScheduleEmployee?> scheduleEmployee(int userId, int year) async =>
      parseScheduleEmployees(
        await _json('$_schedule/employees', {'year': '$year'}),
      ).where((employee) => employee.userId == userId).firstOrNull;

  @override
  Future<List<AbsenceDay>> absences(int employeeId, int year) async =>
      parseAbsenceDays(
        await _json('$_schedule/absence-days', {
          'year': '$year',
          'employee_id': '$employeeId',
        }),
      );

  @override
  Future<List<BasisDocument>> basisDocuments(int employeeId, int year) async =>
      parseBasisDocuments(
        await _json('$_schedule/manual-entries', {
          'year': '$year',
          'employeeId': '$employeeId',
        }),
      );

  @override
  Future<HrContent> basisContent(BasisDocument document) async => (
    name: document.name,
    bytes: await _bytes(
      '$_schedule/manual-entries/${document.entryId}/documents/${document.id}'
      '/download',
    ),
  );
}
