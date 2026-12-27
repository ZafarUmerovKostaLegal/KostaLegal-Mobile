import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/correspondence/data/corr_parsers.dart';
import 'package:kosta_legal/features/correspondence/data/corr_repository_impl.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_models.dart';

import 'corr_test_support.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

const _row = {
  'id': 'd1',
  'registryNumber': 'ИСХ-2026/0004',
  'direction': 'outgoing',
  'counterparty': 'ООО',
  'subject': 'Тема',
  'docType': 'claim',
  'status': 'awaiting_signature',
  'registeredAt': '2026-05-14T05:00:00+00:00',
  'responsibleUserId': 7,
  'responsibleUser': {'id': 7, 'email': 'b@example.test'},
  'partnerUserId': 5,
  'partnerUser': {'id': 5, 'displayName': 'Анна', 'position': 'Партнёр'},
  'commentsCount': 2,
  'hasScan': false,
  'comment': null,
  'rejectionComment': 'Исправить',
  'attachments': [
    {
      'id': 'f1',
      'fileName': 'a b.pdf',
      'contentType': 'application/pdf',
      'sizeBytes': 5,
      'attachmentKind': 'signed',
    },
    {'fileName': 'broken'},
  ],
};

void main() {
  test('a document is read in full', () {
    final doc = parseCorrDocument(_row)!;
    expect(doc.status, CorrStatus.awaitingSignature);
    expect(doc.type, CorrDocType.claim);
    expect(doc.registeredAt, DateTime.utc(2026, 5, 14, 5).toLocal());
    expect(doc.responsible?.name, 'b@example.test');
    expect(doc.partner?.name, 'Анна');
    expect(doc.note, '');
    expect(doc.rejection, 'Исправить');
    expect(doc.files.single.kind, CorrFileKind.signed);
  });

  test('broken rows are skipped and unknown values are replaced', () {
    final page = parseCorrPage({
      'items': [
        null,
        {'id': 'x', 'direction': 'sideways'},
        {'id': 'y', 'direction': 'incoming', 'status': '?', 'docType': '?'},
      ],
      'total': 40,
    });
    expect(page.total, 40);
    expect(page.items.single.status, CorrStatus.progress);
    expect(page.items.single.type, CorrDocType.letter);
    expect(page.items.single.partner, isNull);
    expect(parseCorrPage('x'), const CorrPage());
    expect(parseCorrComments(null), isEmpty);
    expect(
      parseCorrPeople([
        {'id': 2, 'display_name': 'Яна'},
        {'id': 1, 'displayName': 'Анна'},
        {'id': 0},
      ]).map((person) => person.name),
      ['Анна', 'Яна'],
    );
  });

  group('requests', () {
    late List<http.Request> requests;
    late Object? Function(http.Request request) answer;
    late CorrRepositoryImpl repository;

    setUp(() {
      requests = [];
      answer = (_) => _row;
      repository = CorrRepositoryImpl(
        apiClient: ApiClient(
          sessionTokens: _Tokens(),
          gatewayBase: () => 'https://example.test',
          httpClient: MockClient((request) async {
            requests.add(request);
            return http.Response.bytes(
              utf8.encode(jsonEncode(answer(request))),
              200,
            );
          }),
        ),
      );
    });

    String line() => '${requests.last.method} ${requests.last.url.path}';

    test('reading follows the server contract', () async {
      answer = (_) => {
        'items': [_row],
        'total': 1,
      };
      final page = await repository.list({'direction': 'outgoing', 'q': 'а б'});
      expect(page.items.single.id, 'd1');
      expect(line(), 'GET /api/v1/correspondence/');
      expect(requests.last.url.queryParameters['q'], 'а б');

      answer = (_) => {'partnerOutgoingPending': 2, 'partnerIncomingNew': 3};
      expect(
        await repository.stats(),
        const CorrStats(outgoingPending: 2, incomingNew: 3),
      );
      expect(line(), 'GET /api/v1/correspondence/stats');

      answer = (_) => {
        'items': [
          {'id': 'c', 'body': 'Да', 'authorUserId': 9},
          {'id': 'c2', 'body': ''},
        ],
      };
      expect((await repository.comments('d1')).single.author, 'Сотрудник №9');
      expect(line(), 'GET /api/v1/correspondence/d1/comments');

      await repository.partners();
      expect(line(), 'GET /api/v1/users/partners');
      await repository.colleagues();
      expect(line(), 'GET /api/v1/users/colleagues');

      const file = CorrFile(id: 'f1', name: 'a.pdf');
      final content = await repository.preview('d1', file);
      expect(line(), 'GET /api/v1/correspondence/d1/attachments/f1/preview');
      expect(content.name, 'a.pdf');
      await repository.download('d1', file);
      expect(line(), 'GET /api/v1/correspondence/d1/attachments/f1/file');
    });

    test('actions send their bodies', () async {
      await repository.submitReview('d1', 5);
      expect(line(), 'POST /api/v1/correspondence/d1/submit-review');
      expect(jsonDecode(requests.last.body), {'partnerUserId': 5});
      await repository.approve('d1');
      expect(line(), 'POST /api/v1/correspondence/d1/approve');
      await repository.reject('d1', 'Нет');
      expect(line(), 'POST /api/v1/correspondence/d1/reject');
      expect(jsonDecode(requests.last.body), {'comment': 'Нет'});
      await repository.acknowledge('d1');
      expect(line(), 'POST /api/v1/correspondence/d1/acknowledge');
      await repository.archive('d1');
      expect(line(), 'POST /api/v1/correspondence/d1/archive');
      await repository.delete('d1');
      expect(line(), 'DELETE /api/v1/correspondence/d1');
      answer = (_) => {'id': 'c', 'body': 'Да', 'authorUserId': 9};
      expect((await repository.addComment('d1', 'Да')).text, 'Да');
      expect(jsonDecode(requests.last.body), {'body': 'Да'});
      answer = (_) => <String, Object?>{};
      expect(repository.approve('d1'), throwsA(isA<ServerException>()));
    });

    test('registration sends every file', () async {
      final folder = Directory.systemTemp.createTempSync('corr');
      addTearDown(() => folder.deleteSync(recursive: true));
      CorrLocalFile file(String name) {
        final local = File('${folder.path}/$name')..writeAsStringSync(name);
        return (path: local.path, name: name, size: name.length);
      }

      final draft = CorrDraft(
        counterparty: ' OOO ',
        subject: 'Subject',
        type: CorrDocType.act,
        partner: partner,
        files: [file('one.pdf'), file('two.jpg')],
      );
      await repository.registerIncoming(draft);
      expect(line(), 'POST /api/v1/correspondence/incoming');
      final body = requests.last.body;
      expect('name="files"'.allMatches(body), hasLength(2));
      expect(body, contains('filename="one.pdf"'));
      expect(body, contains('filename="two.jpg"'));
      expect(body, matches(RegExp(r'name="partnerUserId"\s+5\s')));
      expect(body, matches(RegExp(r'name="docType"\s+act\s')));
      expect(body, matches(RegExp(r'name="counterparty"\s+OOO\s')));
      expect(body, isNot(contains('name="comment"')));

      await repository.createDraft(draft);
      expect(line(), 'POST /api/v1/correspondence/outgoing/draft');
      await repository.registerOutgoing(
        const CorrDraft(counterparty: 'A', subject: 'B', note: 'N'),
      );
      expect(line(), 'POST /api/v1/correspondence/outgoing');
      expect(requests.last.body, contains('name="comment"'));

      await repository.upload('d1', file('s.pdf'), CorrFileKind.signed);
      expect(line(), 'POST /api/v1/correspondence/d1/attachments');
      expect(requests.last.body, contains('name="file"; filename="s.pdf"'));
      expect(
        requests.last.body,
        matches(RegExp(r'name="attachmentKind"\s+signed\s')),
      );
    });
  });
}
