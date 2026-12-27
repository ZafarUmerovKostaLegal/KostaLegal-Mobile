import 'dart:convert';
import 'dart:typed_data';

import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_letter.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_models.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_repository.dart';

User corrUser(int id, String role, [String? position]) => User(
  id: id,
  email: 'user$id@example.test',
  displayName: 'User $id',
  role: role,
  position: position,
);

final letter = CorrLetter(
  recipient: ' ООО «Ромашка» & Ко ',
  address: 'Ташкент\n\n ул. Мира, 1 ',
  attention: 'Иван Петрович',
  subject: 'Ответ: на запрос / 5',
  text: 'Первый абзац.\n\nВторой <абзац>.',
  date: DateTime(2026, 7, 13),
  signatory: 'Azizbek Akhmadjonov',
  position: 'Партнёр',
);

final partnerUser = corrUser(5, 'Партнер');
final authorUser = corrUser(7, 'Сотрудник');

const partner = CorrPerson(id: 5, name: 'Анна Партнёр', position: 'Партнёр');
const author = CorrPerson(id: 7, name: 'Борис Автор', position: 'Юрист');

const letterFile = CorrFile(
  id: 'f1',
  name: 'letter.pdf',
  mime: 'application/pdf',
  size: 2048,
);

CorrDocument corrDoc(
  String id, {
  CorrDirection direction = CorrDirection.incoming,
  CorrStatus status = CorrStatus.fresh,
  String number = '',
  List<CorrFile> files = const [letterFile],
}) => CorrDocument(
  id: id,
  direction: direction,
  status: status,
  number: number,
  counterparty: 'ООО Ромашка',
  subject: 'Письмо $id',
  registeredAt: DateTime(2026, 5, 14, 10, 5),
  responsibleId: 7,
  responsible: author,
  partnerId: 5,
  partner: partner,
  hasScan: direction == CorrDirection.incoming,
  files: files,
);

CorrDocument withStatus(CorrDocument doc, CorrStatus status) => corrDoc(
  doc.id,
  direction: doc.direction,
  status: status,
  number: status == CorrStatus.awaitingSignature ? 'ИСХ-2026/0009' : doc.number,
  files: doc.files,
);

class FakeCorrRepository implements CorrRepository {
  List<CorrDocument> documents = [];
  CorrStats counters = const CorrStats();
  List<CorrComment> thread = const [];
  int? total;
  Object? failure;
  final failures = <String, Object>{};
  final gates = <String, Future<void>>{};
  final calls = <String>[];
  final queries = <Map<String, String>>[];
  final drafts = <CorrDraft>[];

  Future<T> _run<T>(String name, String call, T Function() body) async {
    calls.add(call);
    await gates[name];
    final error = failure ?? failures[name];
    if (error != null) throw error;
    return body();
  }

  CorrDocument _update(String id, CorrDocument Function(CorrDocument) change) {
    final next = change(documents.firstWhere((doc) => doc.id == id));
    documents = [for (final doc in documents) doc.id == id ? next : doc];
    return next;
  }

  @override
  Future<CorrPage> list(Map<String, String> query) => _run('list', 'list', () {
    queries.add(query);
    final skip = int.parse(query['skip']!);
    final rows = [
      for (final doc in documents)
        if (doc.direction.name == query['direction']) doc,
    ];
    return CorrPage(
      items: rows.skip(skip).take(int.parse(query['limit']!)).toList(),
      total: total ?? rows.length,
    );
  });

  @override
  Future<CorrStats> stats() => _run('stats', 'stats', () => counters);

  @override
  Future<CorrDocument> document(String id) => _run(
    'document',
    'document $id',
    () => documents.firstWhere((doc) => doc.id == id),
  );

  @override
  Future<List<CorrPerson>> partners() =>
      _run('partners', 'partners', () => const [partner]);

  @override
  Future<List<CorrPerson>> colleagues() =>
      _run('colleagues', 'colleagues', () => const [partner, author]);

  Future<CorrDocument> _create(
    String name,
    CorrDraft draft,
    CorrDocument document,
  ) => _run(name, name, () {
    drafts.add(draft);
    documents = [document, ...documents];
    return document;
  });

  @override
  Future<CorrDocument> registerIncoming(CorrDraft draft) =>
      _create('incoming', draft, corrDoc('new', number: 'ВХ-2026/0001'));

  @override
  Future<CorrDocument> registerOutgoing(CorrDraft draft) => _create(
    'outgoing',
    draft,
    corrDoc(
      'new',
      direction: CorrDirection.outgoing,
      status: CorrStatus.progress,
      number: 'ИСХ-2026/0001',
    ),
  );

  @override
  Future<CorrDocument> createDraft(CorrDraft draft) => _create(
    'draft',
    draft,
    corrDoc('new', direction: CorrDirection.outgoing, status: CorrStatus.draft),
  );

  final letters = <CorrLetter>[];

  @override
  Future<CorrDocument> updateDraft(String id, CorrDraft draft) =>
      _run('update', 'update $id', () {
        drafts.add(draft);
        return documents.firstWhere((doc) => doc.id == id);
      });

  @override
  Future<CorrContent> letterFile(CorrLetter letter) =>
      _run('letterFile', 'letterFile', () {
        letters.add(letter);
        return (name: corrLetterFileName(letter), bytes: Uint8List(1));
      });

  @override
  Future<CorrDocument> attachLetter(String id, CorrLetter letter) =>
      _run('attachLetter', 'attachLetter $id', () {
        letters.add(letter);
        return documents.firstWhere((doc) => doc.id == id);
      });

  Future<CorrDocument> _move(
    String name,
    String call,
    String id,
    CorrStatus to,
  ) => _run(name, call, () => _update(id, (doc) => withStatus(doc, to)));

  @override
  Future<CorrDocument> submitReview(String id, int partnerId) =>
      _move('submit', 'submit $id $partnerId', id, CorrStatus.pendingReview);

  @override
  Future<CorrDocument> approve(String id) =>
      _move('approve', 'approve $id', id, CorrStatus.awaitingSignature);

  @override
  Future<CorrDocument> reject(String id, String reason) =>
      _move('reject', 'reject $id $reason', id, CorrStatus.rejected);

  @override
  Future<CorrDocument> acknowledge(String id) =>
      _move('acknowledge', 'acknowledge $id', id, CorrStatus.received);

  Future<void> _drop(String name, String id) => _run(name, '$name $id', () {
    documents = [
      for (final doc in documents)
        if (doc.id != id) doc,
    ];
  });

  @override
  Future<void> archive(String id) => _drop('archive', id);

  @override
  Future<void> delete(String id) => _drop('delete', id);

  @override
  Future<List<CorrComment>> comments(String id) =>
      _run('comments', 'comments $id', () => thread);

  @override
  Future<CorrComment> addComment(String id, String text) => _run(
    'comment',
    'comment $id $text',
    () => CorrComment(id: 'c$text', text: text, authorId: 7, author: 'Борис'),
  );

  @override
  Future<CorrDocument> upload(
    String id,
    CorrLocalFile file,
    CorrFileKind kind,
  ) => _run(
    'upload',
    'upload $id ${file.name} ${kind.name}',
    () => _update(
      id,
      (doc) => corrDoc(
        doc.id,
        direction: doc.direction,
        status: kind == CorrFileKind.signed ? CorrStatus.done : doc.status,
        number: doc.number,
        files: [
          ...doc.files,
          CorrFile(id: 'up', name: file.name, size: file.size, kind: kind),
        ],
      ),
    ),
  );

  CorrContent content = (
    name: 'letter.pdf',
    bytes: Uint8List.fromList(utf8.encode('%PDF-1.7')),
  );

  @override
  Future<CorrContent> download(String id, CorrFile file) =>
      _run('download', 'download $id ${file.id}', () => content);

  @override
  Future<CorrContent> preview(String id, CorrFile file) =>
      _run('preview', 'preview $id ${file.id}', () => content);
}
