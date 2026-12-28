import 'package:equatable/equatable.dart';

class VacationTeam extends Equatable {
  const VacationTeam({
    required this.id,
    required this.name,
    this.memberIds = const {},
  });

  final String id;
  final String name;
  final Set<int> memberIds;

  @override
  List<Object?> get props => [id, name, memberIds];
}

class SchedulePerson extends Equatable {
  const SchedulePerson({
    required this.id,
    required this.name,
    this.authUserId,
    this.email,
    this.note,
  });

  final int id;
  final String name;
  final int? authUserId;
  final String? email;
  final String? note;

  @override
  List<Object?> get props => [id, name, authUserId, email, note];
}

class RosterHidden extends Equatable {
  const RosterHidden({this.userIds = const {}, this.personIds = const {}});

  final Set<int> userIds;
  final Set<int> personIds;

  bool contains(SchedulePerson person) => switch (person.authUserId) {
    final userId? => userIds.contains(userId),
    null => personIds.contains(person.id),
  };

  @override
  List<Object?> get props => [userIds, personIds];
}

class StaffOption extends Equatable {
  const StaffOption({
    required this.userId,
    required this.name,
    this.position,
    this.email,
  });

  final int userId;
  final String name;
  final String? position;
  final String? email;

  @override
  List<Object?> get props => [userId, name, position, email];
}

class PersonDay extends Equatable {
  const PersonDay({
    this.id,
    required this.date,
    required this.kind,
    required this.kindCode,
  });

  final int? id;
  final String date;
  final String kind;
  final int kindCode;

  @override
  List<Object?> get props => [id, date, kind, kindCode];
}

class LeaveDocument extends Equatable {
  const LeaveDocument({
    required this.requestId,
    required this.from,
    required this.to,
    required this.kind,
    this.signed = false,
    this.signedBy,
  });

  final int requestId;
  final String from;
  final String to;
  final String kind;
  final bool signed;
  final String? signedBy;

  @override
  List<Object?> get props => [requestId, from, to, kind, signed, signedBy];
}

class PersonSchedule extends Equatable {
  const PersonSchedule({
    required this.person,
    this.days = const [],
    this.documents = const [],
  });

  final SchedulePerson person;
  final List<PersonDay> days;
  final List<LeaveDocument> documents;

  PersonSchedule copyWith({
    SchedulePerson? person,
    List<PersonDay>? days,
    List<LeaveDocument>? documents,
  }) => PersonSchedule(
    person: person ?? this.person,
    days: days ?? this.days,
    documents: documents ?? this.documents,
  );

  @override
  List<Object?> get props => [person, days, documents];
}

class EntryFile extends Equatable {
  const EntryFile({required this.id, required this.name});

  final int id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}

class ManualEntry extends Equatable {
  const ManualEntry({
    required this.id,
    required this.title,
    required this.from,
    required this.to,
    this.reason,
    this.author,
    this.files = const [],
  });

  final int id;
  final String title;
  final String from;
  final String to;
  final String? reason;
  final String? author;
  final List<EntryFile> files;

  ManualEntry without(int fileId) => ManualEntry(
    id: id,
    title: title,
    from: from,
    to: to,
    reason: reason,
    author: author,
    files: [
      for (final file in files)
        if (file.id != fileId) file,
    ],
  );

  @override
  List<Object?> get props => [id, title, from, to, reason, author, files];
}
