import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/file_manager/data/disk_repository_impl.dart';
import 'package:kosta_legal/features/file_manager/data/file_contents_impl.dart';
import 'package:kosta_legal/features/file_manager/data/file_parsers.dart';
import 'package:kosta_legal/features/file_manager/data/file_uploads_impl.dart';
import 'package:kosta_legal/features/file_manager/data/matters_repository_impl.dart';
import 'package:kosta_legal/features/file_manager/domain/file_models.dart';
import 'package:kosta_legal/features/file_manager/domain/file_repository.dart';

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

  setUp(() {
    requests.clear();
    answer = (_) => _json({'ok': true});
  });

  ApiClient client() => ApiClient(
    sessionTokens: _Tokens(),
    gatewayBase: () => 'https://gw.test',
    httpClient: MockClient((request) async {
      requests.add(request);
      return answer(request);
    }),
  );

  String target(http.Request request) =>
      '${request.method} ${request.url.path}'
      '${request.url.hasQuery ? '?${request.url.query}' : ''}';

  group('disk', () {
    late DiskRepositoryImpl disk;
    setUp(() => disk = DiskRepositoryImpl(apiClient: client()));

    test('reads a folder', () async {
      answer = (_) => _json({
        'folderId': 'f1',
        'path': [
          {'id': 'f1', 'name': 'Договоры'},
        ],
        'level': 'edit',
        'folders': [
          {'id': 'f2', 'name': '2026', 'itemCount': 3, 'hidden': true},
          {'name': 'без id'},
        ],
        'files': [
          {
            'id': 'd',
            'name': 'a.pdf',
            'kind': 'pdf',
            'size': '1 KB',
            'sizeBytes': 1024,
            'updatedAt': '2026-03-01T05:00:00',
          },
        ],
      });
      final view = await disk.browse('f1', hidden: true);
      expect(
        target(requests.single),
        'GET /api/v1/legal-hub/drive?parentId=f1&showHidden=true',
      );
      expect(view.title, 'Договоры');
      expect(view.level, FileLevel.edit);
      expect(view.items.first.count, 3);
      expect(view.items.first.hidden, isTrue);
      expect(view.items.last.size, 1024);
      expect(view.items.last.updatedAt!.toUtc(), DateTime.utc(2026, 3, 1, 5));
    });

    test('sends operations with split ids', () async {
      const items = [
        DiskItem(id: 'f', name: 'Папка', folder: true),
        DiskItem(id: 'd', name: 'Файл'),
      ];
      await disk.transfer(items, null, copy: false);
      await disk.transfer(items, 'x', copy: true);
      await disk.hide(items, hidden: true);
      await disk.remove(items);
      await disk.rename(items.first, 'Новая');
      expect(requests.map(target), [
        'POST /api/v1/legal-hub/drive/move',
        'POST /api/v1/legal-hub/drive/copy',
        'POST /api/v1/legal-hub/drive/hide',
        'POST /api/v1/legal-hub/drive/delete',
        'PATCH /api/v1/legal-hub/drive/folders/f',
      ]);
      expect(jsonDecode(requests.first.body), {
        'folderIds': ['f'],
        'fileIds': ['d'],
        'targetId': null,
      });
    });

    test('resolves the archive link', () async {
      answer = (_) => _json({
        'url': '/api/v1/legal-hub/drive/zipdl/t',
        'fileName': 'a.zip',
        'files': 2,
        'sizeBytes': 9,
      });
      final link = await disk.zip(const [DiskItem(id: 'd', name: 'x')], 'a');
      expect('${link.uri}', 'https://gw.test/api/v1/legal-hub/drive/zipdl/t');
      answer = (_) => _json({'files': 0});
      await expectLater(
        disk.zip(const [], 'a'),
        throwsA(isA<ServerException>()),
      );
    });

    test('manages folder access', () async {
      answer = (_) => _json({
        'acl': [
          {'userId': 5, 'userName': 'Анна', 'level': 'deny', 'note': 'n'},
          {'userId': 0},
        ],
      });
      final grants = await disk.grants('f 1');
      expect(grants.single.level, FileLevel.deny);
      await disk.grants(null);
      await disk.revoke('f1', 5);
      expect(requests.map(target), [
        'GET /api/v1/legal-hub/drive/security?folderId=f%201',
        'GET /api/v1/legal-hub/drive/security',
        'DELETE /api/v1/legal-hub/drive/security/5?folderId=f1',
      ]);
    });
  });

  group('matters', () {
    late MattersRepositoryImpl matters;
    setUp(() => matters = MattersRepositoryImpl(apiClient: client()));

    test('reads the directory', () async {
      answer = (_) => _json({
        'viewer': {'userId': 7, 'canManage': true},
        'clients': [
          {
            'id': 'c',
            'name': 'Альфа',
            'matters': [
              {'id': 'm', 'name': 'Сделка', 'level': 'edit', 'mine': true},
            ],
          },
        ],
        'requestable': [
          {'matterId': 'q', 'matterName': 'Спор', 'clientName': 'Бета'},
        ],
      });
      final directory = await matters.directory();
      expect(directory.userId, 7);
      expect(directory.canManage, isTrue);
      expect(directory.superAdmin, isFalse);
      final matter = directory.clients.single.matters.single;
      expect((matter.clientName, matter.level), ('Альфа', FileLevel.edit));
      final other = directory.requestable.single;
      expect((other.id, other.name, other.clientName), ('q', 'Спор', 'Бета'));
    });

    test('reads a matter and its documents', () async {
      answer = (_) => _json({
        'matter': {'id': 'm', 'name': 'Сделка', 'level': 'read'},
        'client': {'id': 'c', 'name': 'Альфа'},
        'folders': [
          {
            'id': 'a',
            'name': 'Письма',
            'documents': 2,
            'access': {'level': 'read'},
          },
        ],
        'documents': [
          {
            'id': 'd',
            'name': 'a.eml',
            'kind': 'email',
            'checkedOutById': 8,
            'checkedOutBy': 'Борис',
            'access': {'restricted': true, 'level': 'read'},
          },
        ],
      });
      final view = await matters.browse('m', null);
      expect(target(requests.single), 'GET /api/v1/files/matters/m/browse');
      expect(view.matter.clientName, 'Альфа');
      expect(view.folders.single.level, FileLevel.read);
      final doc = view.documents.single;
      expect((doc.lockedById, doc.restricted, doc.readOnly), (8, true, true));
      answer = (_) => _json({});
      await expectLater(
        matters.browse('m', null),
        throwsA(isA<ServerException>()),
      );
    });

    test('reads a document card', () async {
      answer = (_) => _json({
        'document': {'id': 'd', 'name': 'a.txt', 'version': 2},
        'level': 'manage',
        'versions': [
          {'version': 1},
          {'version': 2, 'createdBy': 'Мария'},
        ],
        'activity': [
          {'action': 'open', 'userName': 'Мария', 'at': '2026-03-01T05:00:00Z'},
        ],
      });
      final detail = await matters.document('d');
      expect(detail.versions.map((version) => version.version), [2, 1]);
      expect(detail.activity.single.author.name, 'Мария');
    });

    test('moves to a folder or to the root', () async {
      await matters.moveDocument('d', 'f');
      await matters.moveDocument('d', null);
      await matters.moveFolder('f', 'g');
      expect(requests.map((request) => jsonDecode(request.body)), [
        {'folderId': 'f'},
        {'moveToRoot': true},
        {'parentId': 'g'},
      ]);
    });

    test('sends only the changed property', () async {
      await matters.updateDocument('d', docType: '');
      expect(jsonDecode(requests.single.body), {'docType': ''});
    });

    test('decides requests', () async {
      await matters.decide('r', level: FileLevel.edit);
      await matters.decide('r');
      expect(requests.map((request) => jsonDecode(request.body)), [
        {'approve': true, 'level': 'edit'},
        {'approve': false},
      ]);
    });

    test('keeps favorites, trash and search addresses', () async {
      await matters.favorite(FavoriteKind.folder, 'a', matterId: 'm', on: true);
      await matters.favorite(
        FavoriteKind.folder,
        'a',
        matterId: 'm',
        on: false,
      );
      await matters.purgeTrash(
        const TrashItem(id: 't', name: 'x', folder: true),
      );
      await matters.trash(archived: true);
      await matters.requests();
      await matters.search('иск', kind: FileKind.pdf);
      expect(requests.map(target).toList()..removeLast(), [
        'PUT /api/v1/files/favorites',
        'DELETE /api/v1/files/favorites/folder/a',
        'DELETE /api/v1/files/trash/folder/t',
        'GET /api/v1/files/trash?archived=true',
        'GET /api/v1/files/access-requests?status=pending',
      ]);
      expect(requests.last.url.queryParameters, {'q': 'иск', 'kind': 'pdf'});
    });
  });

  group('contents', () {
    late FileContentsImpl contents;
    setUp(() => contents = FileContentsImpl(apiClient: client()));

    test('previews never ask for a download', () async {
      const doc = FileRef(id: 'd', name: 'a.pdf', matter: true, version: 3);
      const file = FileRef(id: 'f', name: 'b.pdf');
      answer = (_) => http.Response.bytes([1, 2], 200);
      final content = await contents.content(doc, inline: true);
      expect(content.bytes, [1, 2]);
      await contents.content(file, inline: true);
      await contents.content(file);
      final entry = await contents.entry(file, (
        index: 4,
        path: 'a/б.txt',
        folder: false,
        size: 1,
        encrypted: false,
      ));
      expect(entry.name, 'б.txt');
      await contents.attachment(doc, (
        index: 0,
        name: 'x',
        size: 1,
        saved: null,
      ));
      expect(requests.map(target), [
        'GET /api/v1/files/documents/d/content?version=3&inline=true',
        'GET /api/v1/legal-hub/drive/files/f?inline=true',
        'GET /api/v1/legal-hub/drive/files/f',
        'GET /api/v1/legal-hub/drive/files/f/archive/4?inline=true',
        'GET /api/v1/files/documents/d/email/0?version=3&inline=true',
      ]);
    });

    test('a link belongs to the gateway', () async {
      answer = (_) => _json({'url': '/api/v1/files/dl/t'});
      final uri = await contents.link(
        const FileRef(id: 'd', name: 'a', matter: true),
      );
      expect('$uri', 'https://gw.test/api/v1/files/dl/t');
    });

    test('an unreadable archive explains itself', () {
      expect(
        parseArchive({'supported': false, 'reason': 'Повреждён'}).problem,
        'Повреждён',
      );
      final archive = parseArchive({
        'supported': true,
        'total': 1,
        'entries': [
          {'index': 0, 'path': 'a.txt', 'size': 3, 'encrypted': true},
        ],
      });
      expect(archive.entries.single.encrypted, isTrue);
    });

    test('a letter without plain text is cleaned from markup', () {
      final mail = parseMail({
        'subject': 'Тема',
        'html':
            '<style>p{}</style><p>Добрый&nbsp;день,</p><script>x()</script>'
            '<div>сумма &lt;5&#8381;<br>Итог</div>',
        'attachments': [
          {'index': 0, 'name': 'a.pdf', 'size': 10},
        ],
      });
      expect(mail.text, 'Добрый день,\nсумма <5₽\nИтог');
      expect(mail.attachments.single.name, 'a.pdf');
    });
  });

  group('uploads', () {
    late Directory folder;
    late PickedFile file;
    final pauses = <Duration>[];

    setUp(() async {
      pauses.clear();
      folder = await Directory.systemTemp.createTemp('files');
      final source = File('${folder.path}/a.pdf');
      await source.writeAsBytes(List.generate(10, (i) => i));
      file = (path: source.path, name: 'a.pdf', size: 10);
    });
    tearDown(() => folder.delete(recursive: true));

    FileUploadsImpl uploads() => FileUploadsImpl(
      apiClient: client(),
      wait: (pause) async => pauses.add(pause),
    );

    http.Response Function(http.Request) server({
      Map<int, http.Response> replies = const {},
      int chunk = 4,
    }) {
      var received = 0;
      var puts = 0;
      return (request) {
        if (request.method == 'PUT') {
          final reply = replies[puts++];
          if (reply != null) return reply;
          received =
              int.parse(request.url.queryParameters['offset']!) +
              request.bodyBytes.length;
          return _json({'received': received, 'chunkSize': chunk});
        }
        if (request.url.path.endsWith('/complete')) {
          return _json({
            'results': [
              {
                'status': 'version',
                'document': {'name': 'a.pdf'},
              },
            ],
          });
        }
        return _json({
          'id': 'u1',
          'received': request.method == 'GET' ? 8 : 0,
          'chunkSize': chunk,
        }, 201);
      };
    }

    test('a file goes in parts', () async {
      answer = server();
      final sent = <int>[];
      final result = await uploads().upload(
        const UploadTarget(matterId: 'm', folderId: 'f'),
        file,
        UploadSession(),
        onProgress: sent.add,
      );
      expect(result.outcome, UploadOutcome.version);
      expect(sent, [0, 4, 8, 10]);
      expect(requests.map(target), [
        'POST /api/v1/files/matters/m/uploads',
        'PUT /api/v1/files/uploads/u1?offset=0',
        'PUT /api/v1/files/uploads/u1?offset=4',
        'PUT /api/v1/files/uploads/u1?offset=8',
        'POST /api/v1/files/uploads/u1/complete',
      ]);
      final start = jsonDecode(requests.first.body) as Map;
      expect(start['contentType'], 'application/pdf');
      expect(start['allowDuplicate'], false);
      expect(requests[2].bodyBytes, [4, 5, 6, 7]);
    });

    test('a disk upload uses its own address', () async {
      answer = (request) => request.url.path.endsWith('/complete')
          ? _json({
              'file': {'name': 'a (2).pdf'},
            })
          : server()(request);
      final result = await uploads().upload(const UploadTarget(folderId: 'f'), (
        path: file.path,
        name: 'a.pdf',
        size: 4,
      ), UploadSession());
      expect(result.name, 'a (2).pdf');
      expect(target(requests.first), 'POST /api/v1/legal-hub/drive/uploads');
      expect(jsonDecode(requests.first.body), containsPair('parentId', 'f'));
    });

    test('a busy server is asked again', () async {
      answer = server(
        replies: {
          0: _json({'detail': 'Подождите'}, 429),
          1: _json({'detail': 'x'}, 503),
        },
      );
      await uploads().upload(const UploadTarget(), file, UploadSession());
      expect(pauses, const [Duration(seconds: 1), Duration(seconds: 2)]);
    });

    test('a missing part continues from the received place', () async {
      answer = server(
        replies: {
          1: _json({
            'detail': {'message': 'Пропущен фрагмент', 'received': 2},
          }, 409),
        },
      );
      await uploads().upload(const UploadTarget(), file, UploadSession());
      expect(
        [
          for (final request in requests)
            if (request.method == 'PUT') request.url.queryParameters['offset'],
        ],
        ['0', '4', '2', '6'],
      );
    });

    test('an interrupted upload is continued', () async {
      answer = server();
      await uploads().upload(
        const UploadTarget(),
        file,
        UploadSession()..remoteId = 'u1',
      );
      expect(requests.map(target).take(2), [
        'GET /api/v1/legal-hub/drive/uploads/u1',
        'PUT /api/v1/legal-hub/drive/uploads/u1?offset=8',
      ]);
    });

    test('a full disk stops the upload at once', () async {
      answer = (_) => _json({'detail': 'На сервере не хватает места'}, 507);
      await expectLater(
        uploads().upload(const UploadTarget(), file, UploadSession()),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            'На сервере не хватает места',
          ),
        ),
      );
      expect(requests, hasLength(1));
      expect(pauses, isEmpty);
    });

    test('a canceled upload stops and is removed', () async {
      final session = UploadSession();
      final reply = server();
      answer = (request) {
        if (request.method == 'PUT') session.canceled = true;
        return reply(request);
      };
      final service = uploads();
      await expectLater(
        service.upload(const UploadTarget(), file, session),
        throwsA(isA<UploadCanceled>()),
      );
      await service.discard(const UploadTarget(), session);
      expect(
        target(requests.last),
        'DELETE /api/v1/legal-hub/drive/uploads/u1',
      );
    });
  });
}
