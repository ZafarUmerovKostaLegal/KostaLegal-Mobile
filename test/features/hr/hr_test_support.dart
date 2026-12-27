import 'dart:async';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/admin/domain/admin_models.dart';
import 'package:kosta_legal/features/contacts/domain/contacts_models.dart';
import 'package:kosta_legal/features/contacts/domain/contacts_repository.dart';
import 'package:kosta_legal/features/hr/domain/hr_models.dart';
import 'package:kosta_legal/features/hr/domain/hr_repository.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_models.dart';
import 'package:kosta_legal/features/inventory/domain/inventory_repository.dart';
import 'package:kosta_legal/features/vacation/domain/entities/vacation_models.dart';

final samplePhoto = Uint8List.fromList(
  img.encodePng(
    img.fill(
      img.Image(width: 46, height: 40),
      color: img.ColorRgb8(90, 120, 200),
    ),
  ),
);

final staff = [
  AdminUser(
    id: 1,
    name: 'Семён Орлов',
    email: 'orlov@kosta.test',
    role: 'Партнёр',
    position: 'Партнёр',
    ttRole: TimeTrackingRole.manager,
    weeklyCapacity: 37.5,
    createdAt: DateTime(2024, 3, 5),
    updatedAt: DateTime(2026, 1, 9),
  ),
  AdminUser(
    id: 2,
    name: 'Анна Белова',
    email: 'belova@kosta.test',
    role: 'Сотрудник',
    position: 'Юрист',
    createdAt: DateTime(2026, 2),
  ),
  const AdminUser(id: 3, name: 'Уволенный', archived: true),
  const AdminUser(id: 4, name: 'Закрытый', blocked: true),
  AdminUser(
    id: 5,
    name: 'Борис Ким',
    email: 'kim@kosta.test',
    role: 'Администратор',
    createdAt: DateTime(2025),
    picture: 'http://insecure.test/a.png',
  ),
];

const contractFile = PersonnelFile(
  id: 'c1',
  userId: 1,
  slot: 'contract',
  name: 'Договор.pdf',
  type: 'application/pdf',
  size: 2048,
  created: '2026-02-03T10:00:00Z',
);
const scanFile = PersonnelFile(
  id: 's1',
  userId: 1,
  slot: 'id',
  name: 'Паспорт.png',
  type: 'image/png',
  size: 4096,
);
const mainPhoto = PersonnelFile(
  id: 'p1',
  userId: 1,
  slot: 'other',
  name: 'Портрет.jpg',
  type: 'image/jpeg',
  size: 100,
  primary: true,
);

const leaveRequest = LeaveRequest(
  id: 9,
  status: LeaveStatus.approved,
  kind: 'annual_vacation',
  kindCode: 1,
  employeeUserId: 1,
  employeeName: 'Семён Орлов',
  dateFrom: '2026-07-06',
  dateTo: '2026-07-19',
  daysCount: 14,
);

const basisDocument = BasisDocument(
  entryId: 4,
  id: 8,
  name: 'Справка.txt',
  size: 30,
  label: 'Больничный',
  from: '2026-03-02',
  to: '2026-03-04',
);

AbsenceDay absence(String date, [String kind = 'annual_vacation']) =>
    AbsenceDay(
      employeeId: 70,
      name: 'Семён Орлов',
      date: date,
      kind: kind,
      kindCode: kind == 'sick_leave' ? 2 : 1,
    );

class FakeHr implements HrRepository {
  final calls = <String>[];
  final broken = <String>{};
  List<AdminUser> users = staff;
  Map<int, String> versions = {1: 'v1'};
  List<PersonnelFile> documents = [contractFile, scanFile, mainPhoto];
  ScheduleEmployee? employee = const ScheduleEmployee(
    id: 70,
    userId: 1,
    note: 'Июль, две недели',
  );
  Uint8List photoBytes = samplePhoto;
  Uint8List? uploaded;
  Completer<void>? gate;

  Future<T> _do<T>(String call, T Function() value) async {
    calls.add(call);
    await gate?.future;
    if (broken.any(call.startsWith)) throw ServerException('Сбой: $call');
    return value();
  }

  @override
  Future<List<AdminUser>> people() => _do('people', () => users);

  @override
  Future<Map<int, String>> photoVersions() =>
      _do('versions', () => {...versions});

  @override
  Future<Uint8List> photo(int userId, String version) =>
      _do('photo $userId $version', () => photoBytes);

  @override
  Future<PersonnelFile> uploadPhoto(int userId, Uint8List jpeg) =>
      _do('uploadPhoto $userId', () {
        uploaded = jpeg;
        return PersonnelFile(
          id: 'new',
          userId: userId,
          slot: 'photo',
          name: 'photo.jpg',
          primary: true,
          created: 'v2',
        );
      });

  @override
  Future<List<PersonnelFile>> files(int userId) =>
      _do('files $userId', () => [...documents]);

  @override
  Future<void> upload(int userId, DossierSlot slot, HrUpload file) =>
      _do('upload ${slot.id} ${file.name}', () {
        documents = [
          ...documents,
          PersonnelFile(
            id: 'u${documents.length}',
            userId: userId,
            slot: slot.id,
            name: file.name,
            size: file.size,
          ),
        ];
      });

  @override
  Future<HrContent> content(PersonnelFile file) => _do(
    'content ${file.id}',
    () => (
      name: file.name,
      bytes: file.name.endsWith('.pdf')
          ? Uint8List.fromList('%PDF-1'.codeUnits)
          : photoBytes,
    ),
  );

  @override
  Future<void> delete(PersonnelFile file) => _do('delete ${file.id}', () {
    documents = [
      for (final row in documents)
        if (row.id != file.id) row,
    ];
  });

  @override
  Future<List<LeaveRequest>> leaveRequests(int userId) =>
      _do('requests $userId', () => [leaveRequest]);

  @override
  Future<HrContent> leaveApplication(LeaveRequest request) => _do(
    'application ${request.id}',
    () => (name: 'a.pdf', bytes: Uint8List.fromList('%PDF-1'.codeUnits)),
  );

  @override
  Future<ScheduleEmployee?> scheduleEmployee(int userId, int year) =>
      _do('employee $userId $year', () => employee);

  @override
  Future<List<AbsenceDay>> absences(int employeeId, int year) => _do(
    'absences $employeeId $year',
    () => [
      absence('2026-07-07'),
      absence('2026-07-06'),
      absence('2026-03-02', 'sick_leave'),
    ],
  );

  @override
  Future<List<BasisDocument>> basisDocuments(int employeeId, int year) =>
      _do('basis $employeeId $year', () => [basisDocument]);

  @override
  Future<HrContent> basisContent(BasisDocument document) => _do(
    'basisContent ${document.id}',
    () => (
      name: document.name,
      bytes: Uint8List.fromList('Basis text'.codeUnits),
    ),
  );
}

class FakeExtensions implements ContactsRepository {
  bool broken = false;
  List<InternalExtension> rows = const [
    InternalExtension(id: 1, fullName: 'Орлов Семён', extension: '100'),
    InternalExtension(id: 2, fullName: 'семен  орлов', extension: '101'),
  ];

  @override
  Future<List<InternalExtension>> extensions() async {
    if (broken) throw const ServerException('Нет справочника');
    return rows;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeEquipment implements InventoryRepository {
  final queries = <InventoryQuery>[];
  bool broken = false;
  List<InventoryItem> rows = const [
    InventoryItem(
      id: 1,
      uuid: 'u1',
      name: 'Ноутбук Dell',
      categoryId: 1,
      inventoryNumber: 'KL-7',
      serialNumber: 'SN55',
      status: 'in_use',
    ),
    InventoryItem(
      id: 2,
      uuid: 'u2',
      name: 'Монитор',
      categoryId: 1,
      inventoryNumber: 'KL-8',
      serialNumber: 'kl-8',
      status: 'repair',
    ),
  ];

  @override
  Future<InventoryItemsPage> items(InventoryQuery query) async {
    queries.add(query);
    if (broken) throw const ServerException('Склад недоступен');
    return InventoryItemsPage(items: rows, counts: const InventoryCounts());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
