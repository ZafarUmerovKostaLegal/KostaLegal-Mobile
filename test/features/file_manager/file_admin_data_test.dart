import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/file_manager/data/file_parsers.dart';
import 'package:kosta_legal/features/file_manager/data/files_access_repository_impl.dart';
import 'package:kosta_legal/features/file_manager/data/files_admin_repository_impl.dart';
import 'package:kosta_legal/features/file_manager/domain/file_admin_models.dart';
import 'package:kosta_legal/features/file_manager/domain/file_models.dart';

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
  late Object? Function(String path) answer;
  late FilesAccessRepositoryImpl access;
  late FilesAdminRepositoryImpl admin;

  setUp(() {
    requests.clear();
    answer = (_) => {'ok': true};
    final api = ApiClient(
      sessionTokens: _Tokens(),
      gatewayBase: () => 'https://gw.test',
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/v1/users/colleagues') {
          return _json([
            {'id': 5, 'name': 'Анна', 'position': 'Юрист'},
            {'id': 6, 'name': 'Ушёл', 'is_archived': true},
            {'id': 1, 'name': 'Служба', 'email': 'admin@kostalegal.com'},
          ]);
        }
        final body = answer(request.url.path);
        return body is http.Response ? body : _json(body);
      }),
    );
    access = FilesAccessRepositoryImpl(apiClient: api);
    admin = FilesAdminRepositoryImpl(apiClient: api);
  });

  String target(http.Request request) =>
      '${request.method} ${request.url.path.replaceFirst('/api/v1/files', '')}'
      '${request.url.hasQuery ? '?${request.url.query}' : ''}';

  Object? sent() => jsonDecode(requests.last.body);

  test('colleagues without archived and system accounts', () async {
    expect(await access.staff(), [(id: 5, name: 'Анна', position: 'Юрист')]);
  });

  test('matter security joins people with their rules', () async {
    answer = (_) => {
      'matter': {'id': 'm1', 'name': 'Сделка', 'closed': true},
      'pendingRequests': 2,
      'effective': [
        {
          'userId': 5,
          'name': 'stub@users.local',
          'source': 'both',
          'level': 'deny',
          'effective': 'deny',
        },
        {'userId': 9, 'name': 'Мария', 'partner': true, 'level': 'manage'},
      ],
      'acl': [
        {
          'userId': 5,
          'level': 'deny',
          'note': 'стена',
          'grantedBy': 'Мария',
          'until': '2026-05-04T18:59:59Z',
        },
        {'userId': 7, 'userName': 'Гость', 'level': 'read'},
      ],
      'folders': [
        {'id': 'a', 'name': 'Письма', 'inherit': false, 'entries': 1},
      ],
      'documents': [
        {'id': 'd', 'name': 'Акт.pdf', 'folderId': 'a', 'restricted': true},
      ],
    };
    final data = await access.security('m1');
    expect(target(requests.first), 'GET /matters/m1/security');
    expect(data.matter.closed, isTrue);
    expect(data.pending, 2);
    expect(data.members.map((m) => m.name), ['Анна', 'Мария', 'Гость']);
    final anna = data.members.first;
    expect(anna.position, 'Юрист');
    expect(anna.source, AccessSource.both);
    expect(anna.level, FileLevel.deny);
    expect(anna.terms.note, 'стена');
    expect(anna.terms.until!.toUtc(), DateTime.utc(2026, 5, 4, 18, 59, 59));
    expect(data.members[1].explicit, isFalse);
    expect(data.members.last.source, AccessSource.acl);
    expect(data.folders.single.special, isTrue);
    expect(data.documents.single.parentId, 'a');
  });

  test('folder access keeps inheritance and file levels', () async {
    answer = (_) => {
      'folder': {
        'id': 'b',
        'name': 'Входящие',
        'parentId': 'a',
        'inherit': true,
        'path': [
          {'id': 'a', 'name': 'Письма'},
          {'id': 'b', 'name': 'Входящие'},
        ],
      },
      'members': [
        {
          'userId': 5,
          'name': 'Анна',
          'source': 'folder',
          'entry': {'level': 'edit', 'effective': 'edit', 'note': 'n'},
          'inherited': {'level': 'read', 'folderId': 'a', 'folderName': 'П'},
          'effective': 'edit',
          'files': {'1': 'edit'},
          'fileRules': {'1': 'deny', '2': 'странное'},
        },
      ],
      'documents': [
        {'id': '1', 'name': 'Акт.pdf', 'kind': 'pdf', 'createdById': 9},
      ],
    };
    final data = await access.folder('b');
    final member = data.members.single;
    expect(data.parentName, 'Письма');
    expect(member.source, AccessSource.folder);
    expect(member.rule!.level, ShareLevel.edit);
    expect(member.inherited!.level, ShareLevel.read);
    expect(member.fileRules, {'1': ShareLevel.deny});
    expect(data.documents.single.createdById, 9);
  });

  test('rules are written per target', () async {
    await access.putRule(
      (target: AccessTarget.matter, id: 'm 1'),
      RuleInput(
        userId: 5,
        userName: 'Анна',
        level: 'read',
        terms: RuleTerms(
          note: 'до сделки',
          until: DateTime.utc(2026, 5, 4, 18, 59, 59),
        ),
      ),
    );
    expect(target(requests.last), 'PUT /matters/m%201/security');
    expect(sent(), {
      'userId': 5,
      'userName': 'Анна',
      'level': 'read',
      'note': 'до сделки',
      'until': '2026-05-04T18:59:59.000Z',
      'suspendedUntil': null,
    });
    await access.dropRule((target: AccessTarget.folder, id: 'f'), 5);
    expect(target(requests.last), 'DELETE /folders/f/access/5');
    await access.dropRule((target: AccessTarget.document, id: 'd'), 5);
    expect(target(requests.last), 'DELETE /documents/d/access/5');
    await access.inherit('f', on: false);
    expect(target(requests.last), 'PUT /folders/f/inherit');
    expect(sent(), {'inherit': false});
    await access.restrict('d', on: true);
    expect(target(requests.last), 'PUT /documents/d/restricted');
    expect(sent(), {'restricted': true});
  });

  test('matrices', () async {
    answer = (path) => path.endsWith('/matrix')
        ? {
            'matters': [
              {'id': 'm1', 'name': 'Сделка', 'closed': false},
            ],
            'users': [
              {'userId': 5, 'name': 'Анна'},
            ],
            'cells': {'5:m1': 'manage'},
            'explicit': ['5:m1'],
          }
        : {
            'folders': [
              {'id': 'a', 'parentId': null, 'name': 'П', 'inherit': false},
            ],
            'documents': <Object>[],
            'truncated': true,
            'people': [
              {'userId': 5, 'name': 'Анна', 'matterLevel': 'edit'},
            ],
            'folderCells': {'5:a': 'read'},
            'folderRules': {
              '5:a': {'level': 'read', 'effective': null},
            },
          };
    final client = await access.clientMatrix('c1');
    expect(target(requests.first), 'GET /matrix?clientId=c1');
    expect(client.cells['5:m1'], FileLevel.manage);
    expect(client.explicit, {'5:m1'});
    final matter = await access.matterMatrix('m1');
    expect(matter.truncated, isTrue);
    expect(matter.folders.single.inherit, isFalse);
    expect(matter.folderRules['5:a']!.effective, isNull);
    expect(matter.folderCells['5:a'], ShareLevel.read);
  });

  test('audit sends only the chosen filters', () async {
    answer = (_) => {
      'items': [
        {'id': 3, 'action': 'open', 'at': '2026-05-04T05:00:00Z', 'userId': 5},
      ],
      'total': 9,
    };
    final page = await admin.audit((
      query: 'акт',
      actions: {'open', 'download'},
      userId: 5,
      matterId: null,
    ), offset: 100);
    expect(requests.last.url.queryParameters, {
      'userId': '5',
      'action': 'open,download',
      'q': 'акт',
      'limit': '100',
      'offset': '100',
    });
    expect(page.total, 9);
    expect(page.items.single.id, '3');
  });

  test('monitoring sends its token in a header', () async {
    answer = (path) => path.endsWith('/unlock')
        ? {'token': 't', 'expiresAt': 1000}
        : {
            'documents': 4,
            'activeUsers': [
              {'name': 'Анна', 'events': 3},
            ],
            'disk': {'usedPercent': 91.6, 'level': 'critical'},
          };
    final pass = await admin.unlock('secret');
    expect(sent(), {'password': 'secret'});
    expect(pass.expiresAt, DateTime.fromMillisecondsSinceEpoch(1000000));
    final stats = await admin.stats(pass.token);
    expect(requests.last.headers['X-Monitoring-Token'], 't');
    expect(stats.disk!.percent, 92);
    expect(stats.disk!.health, DiskHealth.critical);
    expect(stats.tree, isNull);
    expect(stats.activeUsers.single, (name: 'Анна', count: 3));
    await admin.rebuildTree('t');
    expect(target(requests.last), 'POST /stats/tree/rebuild');
    expect(requests.last.headers['X-Monitoring-Token'], 't');
  });

  test('a locked monitoring keeps its status', () async {
    answer = (_) => _json({'detail': 'Введите пароль'}, 423);
    await expectLater(
      admin.stats('old'),
      throwsA(
        isA<ServerException>().having((e) => e.statusCode, 'status', 423),
      ),
    );
  });

  test('mail rules are created, changed and switched', () async {
    const draft = (
      id: null,
      match: '@client.test',
      subject: '',
      matterId: 'm1',
      folderId: null,
      shared: true,
    );
    await admin.saveMailRule(draft);
    expect(target(requests.last), 'POST /mail/rules');
    expect(sent(), {
      'match': '@client.test',
      'subject': '',
      'matterId': 'm1',
      'folderId': null,
      'scope': 'shared',
    });
    await admin.saveMailRule((
      id: 'r1',
      match: '',
      subject: 'счёт',
      matterId: 'm1',
      folderId: null,
      shared: false,
    ));
    expect(target(requests.last), 'PATCH /mail/rules/r1');
    expect(sent(), {
      'match': '',
      'subject': 'счёт',
      'matterId': 'm1',
      'clearFolder': true,
    });
    await admin.switchMailRule('r1', on: false);
    expect(sent(), {'enabled': false});
    await admin.autofile(on: true);
    expect(target(requests.last), 'PUT /mail/autofile');
    await admin.deleteMailRule('r1');
    expect(target(requests.last), 'DELETE /mail/rules/r1');
  });

  test('template, duplicates, mail sorting, erase and attachments', () async {
    answer = (path) {
      if (path.endsWith('/template')) {
        return {
          'folders': ['A', 'B/C'],
          'canEdit': true,
        };
      }
      if (path.endsWith('/duplicates')) {
        return {
          'groups': [
            {
              'reason': 'message',
              'documents': [
                {
                  'id': '1',
                  'name': 'Письмо.eml',
                  'folderPath': [
                    {'id': 'a', 'name': 'Письма'},
                    {'id': 'b', 'name': 'Анна'},
                  ],
                },
              ],
            },
          ],
        };
      }
      if (path.endsWith('/organize')) {
        return {
          'moved': 2,
          'folders': ['Анна'],
        };
      }
      if (path.endsWith('/erase')) return {'ok': true, 'bytes': 77};
      return {
        'status': 'exists',
        'document': {'id': '9'},
        'folderPath': 'Письма',
        'visible': false,
      };
    };
    expect((await admin.template()).folders, ['A', 'B/C']);
    final group = (await admin.duplicates('m1')).single;
    expect(group.letter, isTrue);
    expect(group.documents.single.path, 'Письма / Анна');
    expect((await admin.organizeMail('m1', 'e')).moved, 2);
    expect(sent(), {'folderId': 'e'});
    expect(
      await admin.erase(const TrashItem(id: 't', name: 'А', folder: true)),
      77,
    );
    expect(target(requests.last), 'DELETE /trash/folder/t/erase');
    final saved = await admin.saveAttachment('d', 2, null);
    expect(target(requests.last), 'POST /documents/d/email/2/save');
    expect(sent(), {'folderId': null});
    expect(saved.outcome, UploadOutcome.exists);
    expect(saved.visible, isFalse);
  });

  test('add-in report', () async {
    answer = (_) => {
      'clients': [
        {'userId': 5, 'host': 'word', 'addinVersion': '1.2', 'online': true},
      ],
      'summary': {'online': 1, 'signinFailures': 4},
    };
    final report = await admin.addins();
    expect(target(requests.last), 'GET /admin/addin-clients?days=30');
    expect(report.failed, 4);
    expect(report.installs.single.version, '1.2');
  });

  test('sharing marks of documents, folders, trash and letters', () {
    final doc = parseDoc({
      'id': '1',
      'access': {'mine': true, 'entries': 2, 'restricted': true},
    })!;
    expect((doc.canShare, doc.rules, doc.restricted), (true, 2, true));
    expect(
      parseFolders([
        {
          'id': 'a',
          'name': 'П',
          'access': {'inherit': false},
        },
        {'id': 'b', 'name': 'В'},
      ]).map((folder) => folder.special),
      [true, false],
    );
    final item = parseTrash({
      'items': [
        {'id': 't', 'storedBytes': 90, 'purgedAt': '2026-05-01T00:00:00Z'},
      ],
    }).single;
    expect((item.stored, item.archived), (90, true));
    final mail = parseMail({
      'attachments': [
        {
          'index': 0,
          'name': 'а.pdf',
          'saved': {'folderPath': 'Письма', 'savedBy': 'Анна'},
        },
      ],
    });
    expect(mail.attachments.single.saved!.folderPath, 'Письма');
  });
}
