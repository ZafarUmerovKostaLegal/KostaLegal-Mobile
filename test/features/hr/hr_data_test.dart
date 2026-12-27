import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/hr/data/hr_repository_impl.dart';
import 'package:kosta_legal/features/hr/domain/hr_models.dart';

import 'hr_test_support.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json'},
);

void main() {
  final requests = <http.Request>[];
  late http.Response Function(http.Request request) answer;
  late HrRepositoryImpl repository;

  setUp(() {
    requests.clear();
    repository = HrRepositoryImpl(
      apiClient: ApiClient(
        sessionTokens: _Tokens(),
        gatewayBase: () => 'https://gw.test',
        httpClient: MockClient((request) async {
          requests.add(request);
          return answer(request);
        }),
      ),
    );
  });

  String last() =>
      '${requests.last.method} ${requests.last.url.path}'
      '${requests.last.url.hasQuery ? '?${requests.last.url.query}' : ''}';

  test('reads people from a plain list', () async {
    answer = (_) => _json([
      {'id': 1, 'display_name': 'Анна', 'created_at': '2026-01-02'},
      {'id': 'x'},
    ]);
    final people = await repository.people();
    expect(people.single.title, 'Анна');
    expect(last(), 'GET /api/v1/users?include_archived=false');
  });

  test('reads photo versions and a photo', () async {
    answer = (_) => _json({
      'items': [
        {'userId': 3, 'updatedAt': '2026-01-01T00:00:00+00:00'},
        {'updatedAt': 'x'},
      ],
    });
    expect(await repository.photoVersions(), {3: '2026-01-01T00:00:00+00:00'});
    answer = (_) => http.Response.bytes([1, 2], 200);
    expect(await repository.photo(3, 'a+b'), [1, 2]);
    expect(last(), 'GET /api/v1/hr/personnel/3/photo?v=a%2Bb');
  });

  test('reads only the files of this person', () async {
    answer = (_) => _json({
      'items': [
        {
          'id': 'f',
          'userId': 1,
          'slot': 'contract',
          'filename': 'Договор.pdf',
          'contentType': 'application/pdf',
          'byteSize': 12,
          'isPrimary': true,
          'createdAt': '2026-01-01',
        },
        {'id': 'g', 'userId': 2, 'filename': 'чужой.pdf'},
        {'userId': 1},
        'мусор',
      ],
    });
    expect(await repository.files(1), const [
      PersonnelFile(
        id: 'f',
        userId: 1,
        slot: 'contract',
        name: 'Договор.pdf',
        type: 'application/pdf',
        size: 12,
        primary: true,
        created: '2026-01-01',
      ),
    ]);
  });

  test('uploads a document with its slot, name and type', () async {
    final folder = Directory.systemTemp.createTempSync('hr');
    addTearDown(() => folder.deleteSync(recursive: true));
    final file = File('${folder.path}/x.docx')..writeAsStringSync('тело');
    answer = (_) => _json({'id': 'n', 'userId': 1}, 201);
    await repository.upload(1, DossierSlot.identity, (
      path: file.path,
      name: 'Скан.docx',
      size: 8,
    ));
    expect(last(), 'POST /api/v1/hr/personnel/1/files');
    final body = utf8.decode(requests.last.bodyBytes);
    expect(body, contains('name="slot"\r\n\r\nid\r\n'));
    expect(body, contains('Скан.docx'));
    expect(body, contains('wordprocessingml.document'));
    expect(body, contains('тело'));
  });

  test('explains when the file has gone', () async {
    await expectLater(
      repository.upload(1, DossierSlot.other, (
        path: '/нет/такого.pdf',
        name: 'такого.pdf',
        size: 8,
      )),
      throwsA(
        isA<ServerException>().having(
          (e) => e.message,
          'message',
          contains('такого.pdf'),
        ),
      ),
    );
    expect(requests, isEmpty);
  });

  test('uploads the photo as a jpeg', () async {
    answer = (_) => _json({
      'id': 'n',
      'userId': 1,
      'filename': 'photo.jpg',
      'createdAt': 'v9',
    }, 201);
    final file = await repository.uploadPhoto(1, Uint8List.fromList([65, 66]));
    expect(file.created, 'v9');
    expect(last(), 'POST /api/v1/hr/personnel/1/photo');
    expect(requests.last.body, contains('content-type: image/jpeg'));
    expect(requests.last.body, contains('filename="photo.jpg"'));
    answer = (_) => _json(null, 201);
    await expectLater(
      repository.uploadPhoto(1, Uint8List(1)),
      throwsA(isA<ServerException>()),
    );
  });

  test('opens and deletes a document', () async {
    answer = (_) => http.Response.bytes([7], 200);
    final content = await repository.content(contractFile);
    expect((content.name, content.bytes.single), ('Договор.pdf', 7));
    expect(last(), 'GET /api/v1/hr/personnel/1/files/c1');
    answer = (_) => http.Response('', 204);
    await repository.delete(contractFile);
    expect(last(), 'DELETE /api/v1/hr/personnel/1/files/c1');
  });

  test('keeps leave requests of this person and opens the form', () async {
    Map<String, Object?> row(int id, int user) => {
      'id': id,
      'employee_user_id': user,
      'date_from': '2026-07-06',
      'date_to': '2026-07-07',
      'status': 'approved',
    };
    answer = (_) => _json({
      'items': [row(1, 1), row(2, 5)],
    });
    expect([for (final r in await repository.leaveRequests(5)) r.id], [2]);
    expect(last(), 'GET /api/v1/vacations/leave-requests?scope=all&status=any');
    answer = (_) => http.Response.bytes([1], 200);
    final form = await repository.leaveApplication(leaveRequest);
    expect(form.name, 'Заявление на отпуск 9.pdf');
    expect(last(), 'GET /api/v1/vacations/leave-requests/9/pdf');
  });

  test('finds the person in the schedule', () async {
    answer = (_) => _json([
      {'id': 70, 'auth_user_id': 1, 'planned_period_note': 'июль'},
      {'id': 71, 'auth_user_id': null},
    ]);
    expect(
      await repository.scheduleEmployee(1, 2026),
      const ScheduleEmployee(id: 70, userId: 1, note: 'июль'),
    );
    expect(await repository.scheduleEmployee(8, 2026), isNull);
    expect(last(), 'GET /api/v1/vacations/schedule/employees?year=2026');
  });

  test('reads absences and basis documents', () async {
    answer = (_) => _json([
      {
        'employee_id': 70,
        'absence_on': '2026-07-06',
        'kind': 'sick_leave',
        'kind_code': 2,
      },
    ]);
    expect((await repository.absences(70, 2026)).single.date, '2026-07-06');
    expect(
      last(),
      'GET /api/v1/vacations/schedule/absence-days?year=2026&employee_id=70',
    );
    answer = (_) => _json({
      'items': [
        {
          'id': 4,
          'label_ru': 'Больничный',
          'date_from': '2026-03-02',
          'date_to': '2026-03-04',
          'documents': [
            {'id': 8, 'original_filename': 'Справка.txt', 'size_bytes': 30},
            {'id': 9},
          ],
        },
        {'id': 5},
      ],
    });
    final documents = await repository.basisDocuments(70, 2026);
    expect(documents.first, basisDocument);
    expect(documents.last.name, 'Документ 9');
    expect(
      last(),
      'GET /api/v1/vacations/schedule/manual-entries?year=2026&employeeId=70',
    );
    answer = (_) => http.Response.bytes([1], 200);
    await repository.basisContent(basisDocument);
    expect(
      last(),
      'GET /api/v1/vacations/schedule/manual-entries/4/documents/8/download',
    );
  });
}
