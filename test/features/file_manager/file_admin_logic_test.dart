import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kosta_legal/features/file_manager/domain/file_access_logic.dart';
import 'package:kosta_legal/features/file_manager/domain/file_admin_logic.dart';
import 'package:kosta_legal/features/file_manager/domain/file_admin_models.dart';
import 'package:kosta_legal/features/file_manager/domain/file_models.dart';

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  group('matter rules', () {
    RuleStep step(
      AccessSource? source,
      FileLevel level, {
      bool closed = false,
      RuleTerms terms = const RuleTerms(),
    }) => matterRuleStep(
      source: source,
      level: level,
      closed: closed,
      terms: terms,
    );

    test('returning to the assigned level removes the extra rule', () {
      expect(step(AccessSource.both, FileLevel.edit), RuleStep.drop);
      expect(
        step(AccessSource.both, FileLevel.read, closed: true),
        RuleStep.drop,
      );
      expect(step(AccessSource.timeTracking, FileLevel.edit), RuleStep.keep);
    });

    test('other levels, terms and outsiders keep a rule of their own', () {
      expect(step(AccessSource.both, FileLevel.read), RuleStep.put);
      expect(
        step(
          AccessSource.both,
          FileLevel.edit,
          terms: const RuleTerms(note: 'до сделки'),
        ),
        RuleStep.put,
      );
      expect(step(AccessSource.acl, FileLevel.edit), RuleStep.put);
      expect(step(null, FileLevel.edit), RuleStep.put);
    });
  });

  group('folder rules', () {
    const plain = FolderMember(userId: 1, name: 'А');
    const ruled = FolderMember(
      userId: 1,
      name: 'А',
      rule: ShareRule(level: ShareLevel.edit),
    );
    const opened = FolderMember(
      userId: 1,
      name: 'А',
      inherited: (level: ShareLevel.read, folderId: 'f', folderName: 'Ф'),
      rule: ShareRule(level: ShareLevel.edit),
    );

    test('own files need a rule only against an opened parent', () {
      expect(
        folderRuleStep(plain, ShareLevel.own, const RuleTerms()),
        RuleStep.keep,
      );
      expect(
        folderRuleStep(ruled, ShareLevel.own, const RuleTerms()),
        RuleStep.drop,
      );
      expect(
        folderRuleStep(opened, ShareLevel.own, const RuleTerms()),
        RuleStep.put,
      );
    });

    test('the inherited level needs no rule unless it is limited in time', () {
      expect(
        folderRuleStep(opened, ShareLevel.read, const RuleTerms()),
        RuleStep.drop,
      );
      expect(
        folderRuleStep(
          opened,
          ShareLevel.read,
          RuleTerms(until: DateTime(2030)),
        ),
        RuleStep.put,
      );
    });

    test('a paused rule still shows its level', () {
      final now = DateTime(2026, 5);
      final member = FolderMember(
        userId: 1,
        name: 'А',
        effective: ShareLevel.own,
        rule: ShareRule(
          level: ShareLevel.edit,
          terms: RuleTerms(suspendedUntil: DateTime(2026, 6)),
        ),
      );
      expect(folderSelection(member, now), ShareLevel.edit);
      expect(folderSelection(member, DateTime(2026, 7)), ShareLevel.own);
    });
  });

  group('matrix', () {
    const anna = (
      id: 5,
      name: 'Анна',
      position: '',
      partner: false,
      level: FileLevel.edit,
    );
    const matrix = MatterMatrix(
      folders: [
        (id: 'a', parentId: null, name: 'Письма', inherit: true),
        (id: 'b', parentId: 'a', name: 'Входящие', inherit: true),
        (id: 'x', parentId: 'gone', name: 'Архив', inherit: true),
      ],
      documents: [
        ShareFile(id: '1', name: 'Иск.pdf', folderId: 'b', createdById: 9),
        ShareFile(
          id: '2',
          name: 'Тайна.pdf',
          folderId: 'b',
          createdById: 9,
          restricted: true,
        ),
        ShareFile(id: '3', name: 'Свой.pdf', folderId: 'a', createdById: 5),
        ShareFile(id: '4', name: 'Корень.pdf', createdById: 9),
      ],
      people: [anna],
      folderCells: {'5:b': ShareLevel.read, '5:a': ShareLevel.deny},
      fileRules: {
        '5:4': ShareRule(level: ShareLevel.edit, effective: ShareLevel.edit),
      },
    );

    test('file access follows folder, author, rule and secrecy', () {
      ShareLevel at(int index) =>
          fileCell(matrix, anna, matrix.documents[index]);
      expect(at(0), ShareLevel.read);
      expect(at(1), ShareLevel.none);
      expect(at(2), ShareLevel.deny);
      expect(at(3), ShareLevel.edit);
      expect(folderCell(matrix, anna, 'x'), ShareLevel.own);
    });

    test('tree opens on demand and search reveals the path', () {
      List<String> names(List<MatrixRow> rows) => [
        for (final row in rows) row.folder?.name ?? row.file!.name,
      ];
      expect(names(matrixRows(matrix)), ['Архив', 'Письма', 'Корень.pdf']);
      expect(names(matrixRows(matrix, opened: {'a'})), [
        'Архив',
        'Письма',
        'Входящие',
        'Свой.pdf',
        'Корень.pdf',
      ]);
      expect(names(matrixRows(matrix, query: 'иск')), [
        'Письма',
        'Входящие',
        'Иск.pdf',
      ]);
      expect(matrixPeople(matrix, onlyRules: true), [anna]);
      expect(matrixPeople(matrix, query: 'борис'), isEmpty);
    });
  });

  test('people are ordered walls, temporary, explicit, assigned', () {
    final members = [
      const SecurityMember(userId: 1, name: 'Г'),
      const SecurityMember(userId: 2, name: 'В', source: AccessSource.acl),
      SecurityMember(
        userId: 3,
        name: 'Б',
        source: AccessSource.acl,
        rule: RuleTerms(until: DateTime(2030)),
      ),
      const SecurityMember(
        userId: 4,
        name: 'А',
        source: AccessSource.both,
        level: FileLevel.deny,
      ),
    ];
    expect(securityPeople(members).map((m) => m.userId), [4, 3, 2, 1]);
    expect(
      securityPeople(
        members,
        filter: PeopleFilter.inherited,
      ).map((m) => m.userId),
      [1],
    );
  });

  test('journal days are split and named', () {
    final now = DateTime(2026, 5, 4, 12);
    final days = auditDays([
      AuditEvent(id: '1', at: DateTime(2026, 5, 4, 9)),
      AuditEvent(id: '2', at: DateTime(2026, 5, 3, 23)),
      AuditEvent(id: '3', at: DateTime(2026, 5, 3, 1)),
    ]);
    expect(days.map((day) => day.events.length), [1, 2]);
    expect(dayTitle(days[0].day!, now), 'Сегодня');
    expect(dayTitle(days[1].day!, now), 'Вчера');
    expect(dayTitle(DateTime(2025, 1, 2), now), contains('2025'));
  });

  test('csv quotes separators', () {
    final csv = auditCsv([
      AuditEvent(
        id: '1',
        at: DateTime(2026, 5, 4, 9, 5),
        userName: 'Анна',
        action: 'erase',
        targetName: 'А; "Б"',
      ),
    ]);
    expect(csv.startsWith('\ufeffКогда;'), isTrue);
    expect(
      csv.split('\n').last,
      '04.05.2026 09:05:00;Анна;Удалено навсегда;;"А; ""Б""";',
    );
  });

  test('add-in versions compare by number', () {
    expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(compareVersions('1.0', '1.0.0'), 0);
    final people = addinPeople(const [
      AddinInstall(userId: 1, userName: 'А', version: '1.9'),
      AddinInstall(userId: 2, userName: 'Б', version: '1.10', online: true),
      AddinInstall(userId: 1, sso: 'consent'),
    ]);
    expect(people.map((person) => person.id), [2, 1]);
    expect(people.last.outdated, isTrue);
    expect(people.last.problem, isTrue);
    expect(people.first.outdated, isFalse);
  });

  test('a whole company is offered only for its own domain', () {
    expect(suggestedDomain('ivan@client.com'), 'client.com');
    expect(suggestedDomain('ivan@gmail.com'), isNull);
    expect(suggestedDomain('@client.com'), isNull);
    expect(suggestedDomain('ivan@client'), isNull);
    expect(mailMatchLabel('client.com'), 'Все из @client.com');
    expect(mailWords('счёт, invoice;; '), ['счёт', 'invoice']);
  });

  test('template lines are cleaned', () {
    expect(templateFolders(' A / B \n\na/b\n/C/\n / '), ['A/B', 'C']);
  });

  group('document filters', () {
    final now = DateTime(2026, 5, 10, 8);
    MatterDoc doc(String name, DateTime at) =>
        MatterDoc(id: name, name: name, created: (name: 'Анна', at: at));

    test('letters use the date in their name', () {
      final letter = doc('2026-05-04 Письмо.eml', DateTime(2026, 5, 9, 23));
      expect(documentDay(letter), DateTime(2026, 5, 4));
      const week = DocFilter(dates: DocDates.week);
      expect(week.accepts(letter, now), isTrue);
      expect(week.accepts(doc('2026-05-03_Письмо.eml', now), now), isFalse);
    });

    test('author, kind and own period narrow the list', () {
      final file = doc('Акт.pdf', DateTime(2026, 5, 9, 23));
      expect(const DocFilter(author: 'Борис').accepts(file, now), isFalse);
      expect(
        const DocFilter(author: 'Анна', kind: FileKind.file).accepts(file, now),
        isTrue,
      );
      expect(
        DocFilter(
          dates: DocDates.custom,
          days: (from: DateTime(2026, 5, 9), to: DateTime(2026, 5, 9)),
        ).accepts(file, now),
        isTrue,
      );
    });
  });

  test('letters are sorted only in the common mail folder', () {
    MatterView view(String? folder, {FileLevel level = FileLevel.edit}) =>
        MatterView(
          matter: FilesMatter(id: 'm', name: 'М', level: level),
          folderId: folder,
          folders: const [
            FolderNode(id: 'c', name: 'Correspondence'),
            FolderNode(id: 'e', name: 'Emails', parentId: 'c'),
          ],
          documents: const [MatterDoc(id: '1', name: 'Письмо.EML')],
        );
    expect(canOrganizeMail(view('e')), isTrue);
    expect(canOrganizeMail(view('c')), isFalse);
    expect(canOrganizeMail(view('e', level: FileLevel.read)), isFalse);
  });
}
