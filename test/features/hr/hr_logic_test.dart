import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/contacts/domain/contacts_models.dart';
import 'package:kosta_legal/features/hr/domain/hr_logic.dart';
import 'package:kosta_legal/features/hr/domain/hr_models.dart';

import 'hr_test_support.dart';

void main() {
  final people = hrStaff(staff);
  List<int> ids(HrFilter filter) => [
    for (final user in hrPeople(people, filter)) user.id,
  ];

  test('archived and blocked people are left out', () {
    expect([for (final user in people) user.id], [1, 2, 5]);
  });

  test('search ignores case and ё, looks at every field', () {
    expect(ids(const HrFilter(query: ' СЕМЕН ')), [1]);
    expect(ids(const HrFilter(query: 'kim@')), [5]);
    expect(ids(const HrFilter(query: 'юрист')), [2]);
    expect(ids(const HrFilter(query: 'админ')), [5]);
    expect(ids(const HrFilter(query: 'нет такого')), isEmpty);
  });

  test('filters and sorts', () {
    expect(ids(const HrFilter()), [2, 5, 1]);
    expect(ids(const HrFilter(sort: HrSort.position)), [5, 1, 2]);
    expect(ids(const HrFilter(sort: HrSort.newest)), [2, 5, 1]);
    expect(ids(const HrFilter(position: 'Юрист')), [2]);
    expect(ids(const HrFilter(role: 'Партнёр')), [1]);
    expect(
      const HrFilter(role: 'a', position: 'b', sort: HrSort.newest).count,
      3,
    );
    expect(const HrFilter(query: 'x').count, 0);
  });

  test('people without a date go last when sorting by newest', () {
    final rows = hrPeople([
      staff[2],
      staff[0],
    ], const HrFilter(sort: HrSort.newest));
    expect(rows.first.id, 1);
  });

  test('counts and choices', () {
    expect(hrStats(people, {1: 'v'}), (
      total: 3,
      photos: 2,
      partners: 1,
      positions: 2,
    ));
    expect(hrPositions(people), ['Партнёр', 'Юрист']);
    expect(hrRoles(people), ['Администратор', 'Партнёр', 'Сотрудник']);
  });

  test('extension prefers the exact name and skips nameless rows', () {
    const rows = [
      InternalExtension(id: 0, fullName: ' ', extension: '1'),
      InternalExtension(id: 1, fullName: 'Семён Орлов (офис)', extension: '2'),
      InternalExtension(id: 2, fullName: 'семен  орлов', extension: '3'),
    ];
    expect(hrExtension(staff[0], rows), '3');
    expect(hrExtension(staff[0], rows.sublist(0, 2)), '2');
    expect(hrExtension(staff[0], rows.sublist(0, 1)), isNull);
  });

  test('checks files before sending', () {
    HrUpload file(String name, [int size = 10]) =>
        (path: '/f', name: name, size: size);
    expect(dossierProblem(file('Скан.PDF')), isNull);
    expect(dossierProblem(file('Скан.pdf', dossierSizeLimit)), isNull);
    expect(dossierProblem(file('a.zip')), contains('не принимается'));
    expect(dossierProblem(file('a.pdf', 0)), contains('пустой'));
    expect(
      dossierProblem(file('a.pdf', dossierSizeLimit + 1)),
      contains('25 МБ'),
    );
    expect(photoProblem(file('a.heic')), isNull);
    expect(photoProblem(file('a.pdf')), contains('JPG'));
    expect(photoProblem(file('a.jpg', 0)), contains('пустой'));
    expect(photoProblem(file('a.jpg', photoSourceLimit + 1)), isNotNull);
  });

  test('knows images and dossier files', () {
    expect(isPersonnelImage(scanFile), isTrue);
    expect(isPersonnelImage(contractFile), isFalse);
    const photo = PersonnelFile(
      id: 'x',
      userId: 1,
      slot: 'photo',
      name: 'photo.jpg',
    );
    expect(dossierFiles([contractFile, photo]), [contractFile]);
  });

  test('joins neighbouring absence days, also over a month end', () {
    final spans = absenceSpans([
      absence('2026-03-01'),
      absence('2026-02-28'),
      absence('2026-03-02', 'sick_leave'),
      absence('2026-03-04', 'sick_leave'),
    ]);
    expect(
      [for (final span in spans) (span.from, span.to, span.days)],
      [
        ('2026-02-28', '2026-03-01', 2),
        ('2026-03-02', '2026-03-02', 1),
        ('2026-03-04', '2026-03-04', 1),
      ],
    );
    expect(absenceSpans(const []), isEmpty);
  });
}
