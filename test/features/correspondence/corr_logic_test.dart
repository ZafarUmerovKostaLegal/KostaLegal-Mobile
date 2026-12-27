import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/files/file_view.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_logic.dart';
import 'package:kosta_legal/features/correspondence/domain/corr_models.dart';

import 'corr_test_support.dart';

void main() {
  final head = corrUser(1, 'Главный администратор');
  final admin = corrUser(2, 'Администратор');
  final office = corrUser(3, 'Офис-менеджер');
  final it = corrUser(4, 'IT отдел');
  final otherPartner = corrUser(6, 'Партнёр');
  final other = corrUser(8, 'Сотрудник');
  CorrDocument out(CorrStatus status) =>
      corrDoc('o', direction: CorrDirection.outgoing, status: status);

  test('the registry is managed by the same roles as on the web', () {
    expect([head, admin, office, partnerUser].every(canManageCorr), isTrue);
    expect([it, authorUser, null].any(canManageCorr), isFalse);
    expect(corrTabs(partnerUser), CorrTab.values);
    expect(corrTabs(admin), isNot(contains(CorrTab.attention)));
  });

  test('only the assigned partner or the main administrator reviews', () {
    final doc = out(CorrStatus.pendingReview);
    expect(canReviewCorr(doc, partnerUser), isTrue);
    expect(canReviewCorr(doc, head), isTrue);
    for (final user in [otherPartner, admin, office, authorUser, null]) {
      expect(canReviewCorr(doc, user), isFalse);
    }
    expect(canReviewCorr(doc, corrUser(5, 'Сотрудник')), isFalse);
    expect(
      canReviewCorr(doc, corrUser(5, 'Сотрудник', 'IT specialist')),
      isTrue,
    );
    expect(canReviewCorr(out(CorrStatus.draft), partnerUser), isFalse);
  });

  test('incoming mail is received by its partner once', () {
    expect(canAcknowledgeCorr(corrDoc('i'), partnerUser), isTrue);
    expect(canAcknowledgeCorr(corrDoc('i'), authorUser), isFalse);
    expect(
      canAcknowledgeCorr(
        corrDoc('i', status: CorrStatus.received),
        partnerUser,
      ),
      isFalse,
    );
    expect(canAcknowledgeCorr(out(CorrStatus.progress), partnerUser), isFalse);
  });

  test('the author sends drafts and refused letters, and signs', () {
    for (final status in [CorrStatus.draft, CorrStatus.rejected]) {
      expect(canSubmitCorr(out(status), authorUser), isTrue);
      expect(canSubmitCorr(out(status), other), isFalse);
    }
    expect(canSubmitCorr(out(CorrStatus.done), authorUser), isFalse);
    final signing = out(CorrStatus.awaitingSignature);
    expect(canSignCorr(signing, authorUser), isTrue);
    expect(canSignCorr(signing, office), isTrue);
    expect(canSignCorr(signing, other), isFalse);
    expect(canSignCorr(signing, null), isFalse);
  });

  test('the query describes the tab, the filter and the search', () {
    expect(
      corrQuery(
        direction: CorrDirection.outgoing,
        tab: CorrTab.attention,
        skip: 0,
        userId: 5,
        filter: const CorrFilter(partner: author),
      ),
      {
        'direction': 'outgoing',
        'skip': '0',
        'limit': '20',
        'status': 'pending_review',
        'partnerUserId': '5',
      },
    );
    expect(
      corrQuery(
        direction: CorrDirection.incoming,
        tab: CorrTab.attention,
        skip: 0,
        userId: 5,
      )['status'],
      'new,progress,approval',
    );
    expect(
      corrQuery(
        direction: CorrDirection.incoming,
        tab: CorrTab.work,
        skip: 20,
        userId: 5,
        search: ' иск ',
        filter: CorrFilter(
          types: const {CorrDocType.claim, CorrDocType.letter},
          partner: partner,
          responsible: author,
          from: DateTime(2026, 5, 1),
          to: DateTime(2026, 5, 9),
        ),
      ),
      {
        'direction': 'incoming',
        'skip': '20',
        'limit': '20',
        'statusGroup': 'work',
        'partnerUserId': '5',
        'responsibleUserId': '7',
        'dateFrom': '2026-05-01',
        'dateTo': '2026-05-09',
        'docType': 'letter,claim',
        'q': 'иск',
      },
    );
  });

  test('a form names the first missing field', () {
    CorrDraft draft({
      String to = 'ООО',
      String subject = 'Тема',
      CorrPerson? person = partner,
      List<CorrLocalFile> files = const [(path: '/a', name: 'a', size: 1)],
    }) => CorrDraft(
      counterparty: to,
      subject: subject,
      partner: person,
      files: files,
    );
    const incoming = CorrFormKind.incoming;
    expect(
      corrDraftProblem(draft(person: null), incoming),
      'Выберите партнёра',
    );
    expect(corrDraftProblem(draft(to: ' '), incoming), 'Укажите отправителя');
    expect(
      corrDraftProblem(draft(to: ''), CorrFormKind.outgoing),
      'Укажите получателя',
    );
    expect(
      corrDraftProblem(draft(subject: ''), incoming),
      'Укажите тему письма',
    );
    expect(
      corrDraftProblem(draft(files: const []), incoming),
      'Приложите фото или скан документа',
    );
    expect(
      corrDraftProblem(draft(files: const []), CorrFormKind.review),
      'Приложите файл письма',
    );
    expect(corrDraftProblem(draft(), incoming), isNull);
    expect(
      corrDraftProblem(
        draft(person: null, files: const []),
        CorrFormKind.outgoing,
      ),
      isNull,
    );
  });

  test('empty, huge and unsuitable files are refused', () {
    expect(corrFileProblem((path: '', name: 'a', size: 0)), isNotNull);
    expect(
      corrFileProblem((path: '', name: 'a', size: corrFileLimit + 1)),
      'Файл «a» больше 15 МБ',
    );
    const word = (path: '', name: 'a.docx', size: 5);
    expect(corrFileProblem(word), isNull);
    expect(corrFileProblem(word, signed: true), contains('PDF'));
    expect(
      corrFileProblem((path: '', name: 'A.PDF', size: 5), signed: true),
      isNull,
    );
  });

  test('the preview is chosen by the content', () {
    FileView of(List<int> bytes) => fileViewOf(Uint8List.fromList(bytes));
    expect(of(utf8.encode('%PDF-1')), FileView.pdf);
    expect(of([0xFF, 0xD8, 0xFF, 0]), FileView.image);
    expect(of(utf8.encode('RIFF0000WEBP')), FileView.image);
    expect(of(utf8.encode('0000ftypheic')), FileView.image);
    expect(of(utf8.encode('PK')), FileView.other);
    expect(of([]), FileView.other);
  });

  test('numbers, sizes and people are readable', () {
    expect(corrNumber(corrDoc('a', number: 'ВХ-1')), 'ВХ-1');
    expect(corrNumber(out(CorrStatus.pendingReview)), 'На проверке');
    expect(corrNumber(corrDoc('a')), 'Без номера');
    expect(corrSize(0), '—');
    expect(corrSize(10), '1 КБ');
    expect(corrSize(3 * 1024 * 1024), '3.0 МБ');
    expect(corrMoment(DateTime(2026, 5, 4, 9, 7)), '04.05.2026 09:07');
    expect(corrMoment(null), '—');
    expect(searchCorrPeople([partner, author], 'партнер'), [partner]);
    expect(searchCorrPeople([partner, author], ''), hasLength(2));
    expect(
      CorrFilter(types: const {CorrDocType.act}, to: DateTime(2026)).count,
      2,
    );
  });
}
