import 'dart:typed_data';

import 'package:equatable/equatable.dart';

typedef HrUpload = ({String path, String name, int size});

typedef HrContent = ({String name, Uint8List bytes});

enum DossierSlot {
  contract('contract', 'Трудовой договор', 'Основной договор и допсоглашения'),
  identity(
    'id',
    'Документ, удостоверяющий личность',
    'Паспорт / ID — сканы для кадрового дела',
  ),
  education('education', 'Образование', 'Дипломы и сертификаты'),
  medical('medical', 'Медицинские справки', 'При необходимости по должности'),
  orders('orders', 'Приказы', 'Приказы о приёме, переводе, отпуске и другие'),
  other('other', 'Прочие документы', 'Любые дополнительные файлы личного дела');

  const DossierSlot(this.id, this.title, this.hint);

  final String id;
  final String title;
  final String hint;
}

class PersonnelFile extends Equatable {
  const PersonnelFile({
    required this.id,
    required this.userId,
    required this.slot,
    required this.name,
    this.type = '',
    this.size = 0,
    this.primary = false,
    this.created = '',
  });

  final String id;
  final int userId;
  final String slot;
  final String name;
  final String type;
  final int size;
  final bool primary;
  final String created;

  @override
  List<Object?> get props => [
    id,
    userId,
    slot,
    name,
    type,
    size,
    primary,
    created,
  ];
}

class ScheduleEmployee extends Equatable {
  const ScheduleEmployee({required this.id, this.userId, this.note = ''});

  final int id;
  final int? userId;
  final String note;

  @override
  List<Object?> get props => [id, userId, note];
}

class BasisDocument extends Equatable {
  const BasisDocument({
    required this.entryId,
    required this.id,
    required this.name,
    this.size = 0,
    this.label = '',
    this.from = '',
    this.to = '',
  });

  final int entryId;
  final int id;
  final String name;
  final int size;
  final String label;
  final String from;
  final String to;

  @override
  List<Object?> get props => [entryId, id, name, size, label, from, to];
}

class AbsenceSpan extends Equatable {
  const AbsenceSpan({
    required this.from,
    required this.to,
    required this.kind,
    required this.kindCode,
    required this.days,
  });

  final String from;
  final String to;
  final String kind;
  final int kindCode;
  final int days;

  @override
  List<Object?> get props => [from, to, kind, kindCode, days];
}
