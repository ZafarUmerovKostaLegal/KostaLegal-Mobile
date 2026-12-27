import 'dart:typed_data';

import 'package:equatable/equatable.dart';

enum CorrDirection { incoming, outgoing }

enum CorrStatus {
  draft('draft', 'Черновик'),
  pendingReview('pending_review', 'На согласовании'),
  rejected('rejected', 'Отклонено'),
  fresh('new', 'Новое'),
  received('received', 'Получено'),
  progress('progress', 'В работе'),
  approval('approval', 'На согласовании'),
  awaitingSignature('awaiting_signature', 'Ожидает подписи'),
  done('done', 'Завершено');

  const CorrStatus(this.key, this.label);

  final String key;
  final String label;
}

enum CorrDocType {
  letter('Письмо'),
  request('Запрос'),
  claim('Претензия'),
  demand('Требование'),
  notification('Уведомление'),
  application('Заявление'),
  complaint('Жалоба'),
  lawsuit('Исковое заявление'),
  court('Судебный документ'),
  enforcement('Исполнительный документ'),
  decision('Решение'),
  fine('Штраф'),
  contract('Договор'),
  addendum('Дополнительное соглашение'),
  act('Акт'),
  financial('Финансовый документ'),
  proposal('Коммерческое предложение'),
  other('Иное'),
  note('Записка');

  const CorrDocType(this.label);

  final String label;

  static List<CorrDocType> get selectable => [
    for (final type in values)
      if (type != note) type,
  ];
}

enum CorrFileKind { scan, attachment, signed }

enum CorrTab {
  all('Все'),
  attention('Нужно посмотреть'),
  work('В работе'),
  awaitingSignature('Ожидает подписи'),
  done('Завершено');

  const CorrTab(this.label);

  final String label;
}

class CorrPerson extends Equatable {
  const CorrPerson({required this.id, required this.name, this.position = ''});

  final int id;
  final String name;
  final String position;

  @override
  List<Object?> get props => [id, name, position];
}

class CorrFile extends Equatable {
  const CorrFile({
    required this.id,
    required this.name,
    this.mime = '',
    this.size = 0,
    this.kind = CorrFileKind.attachment,
  });

  final String id;
  final String name;
  final String mime;
  final int size;
  final CorrFileKind kind;

  @override
  List<Object?> get props => [id, name, mime, size, kind];
}

class CorrComment extends Equatable {
  const CorrComment({
    required this.id,
    required this.text,
    required this.authorId,
    required this.author,
    this.createdAt,
  });

  final String id;
  final String text;
  final int authorId;
  final String author;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [id, text, authorId, author, createdAt];
}

class CorrDocument extends Equatable {
  const CorrDocument({
    required this.id,
    required this.direction,
    required this.status,
    this.number = '',
    this.counterparty = '',
    this.subject = '',
    this.type = CorrDocType.letter,
    this.registeredAt,
    this.createdAt,
    this.responsibleId = 0,
    this.responsible,
    this.partnerId,
    this.partner,
    this.commentsCount = 0,
    this.hasScan = false,
    this.note = '',
    this.rejection = '',
    this.files = const [],
  });

  final String id;
  final CorrDirection direction;
  final CorrStatus status;
  final String number;
  final String counterparty;
  final String subject;
  final CorrDocType type;
  final DateTime? registeredAt;
  final DateTime? createdAt;
  final int responsibleId;
  final CorrPerson? responsible;
  final int? partnerId;
  final CorrPerson? partner;
  final int commentsCount;
  final bool hasScan;
  final String note;
  final String rejection;
  final List<CorrFile> files;

  bool get incoming => direction == CorrDirection.incoming;

  @override
  List<Object?> get props => [
    id,
    direction,
    status,
    number,
    counterparty,
    subject,
    type,
    registeredAt,
    createdAt,
    responsibleId,
    responsible,
    partnerId,
    partner,
    commentsCount,
    hasScan,
    note,
    rejection,
    files,
  ];
}

class CorrPage extends Equatable {
  const CorrPage({this.items = const [], this.total = 0});

  final List<CorrDocument> items;
  final int total;

  @override
  List<Object?> get props => [items, total];
}

class CorrStats extends Equatable {
  const CorrStats({this.outgoingPending = 0, this.incomingNew = 0});

  final int outgoingPending;
  final int incomingNew;

  int of(CorrDirection direction) =>
      direction == CorrDirection.incoming ? incomingNew : outgoingPending;

  @override
  List<Object?> get props => [outgoingPending, incomingNew];
}

class CorrFilter extends Equatable {
  const CorrFilter({
    this.types = const {},
    this.partner,
    this.responsible,
    this.from,
    this.to,
  });

  final Set<CorrDocType> types;
  final CorrPerson? partner;
  final CorrPerson? responsible;
  final DateTime? from;
  final DateTime? to;

  int get count =>
      (types.isEmpty ? 0 : 1) +
      (partner == null ? 0 : 1) +
      (responsible == null ? 0 : 1) +
      (from == null && to == null ? 0 : 1);

  @override
  List<Object?> get props => [types, partner, responsible, from, to];
}

class CorrDraft extends Equatable {
  const CorrDraft({
    required this.counterparty,
    required this.subject,
    this.type = CorrDocType.letter,
    this.note = '',
    this.partner,
    this.files = const [],
  });

  final String counterparty;
  final String subject;
  final CorrDocType type;
  final String note;
  final CorrPerson? partner;
  final List<CorrLocalFile> files;

  @override
  List<Object?> get props => [
    counterparty,
    subject,
    type,
    note,
    partner,
    files,
  ];
}

typedef CorrLocalFile = ({String path, String name, int size});

typedef CorrContent = ({String name, Uint8List bytes});
