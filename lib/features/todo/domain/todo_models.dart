import 'package:equatable/equatable.dart';

class TodoLabel extends Equatable {
  const TodoLabel({
    required this.id,
    required this.title,
    required this.color,
    this.position = 0,
  });

  final int id;
  final String title;
  final String color;
  final int position;

  @override
  List<Object?> get props => [id, title, color, position];
}

class TodoCheckItem extends Equatable {
  const TodoCheckItem({
    required this.id,
    required this.title,
    this.done = false,
    this.position = 0,
  });

  final int id;
  final String title;
  final bool done;
  final int position;

  @override
  List<Object?> get props => [id, title, done, position];
}

class TodoAttachment extends Equatable {
  const TodoAttachment({
    required this.id,
    required this.name,
    this.mimeType,
    this.sizeBytes,
    this.mediaUrl,
  });

  final int id;
  final String name;
  final String? mimeType;
  final int? sizeBytes;
  final String? mediaUrl;

  bool get isImage {
    final mime = mimeType?.toLowerCase() ?? '';
    if (mime.startsWith('image/')) return !mime.contains('svg');
    final dot = name.lastIndexOf('.');
    if (dot < 0) return false;
    return const {
      'png',
      'jpg',
      'jpeg',
      'gif',
      'webp',
      'bmp',
    }.contains(name.substring(dot + 1).toLowerCase());
  }

  @override
  List<Object?> get props => [id, name, mimeType, sizeBytes, mediaUrl];
}

class TodoComment extends Equatable {
  const TodoComment({
    required this.id,
    required this.userId,
    required this.body,
    this.createdAt,
  });

  final int id;
  final int userId;
  final String body;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [id, userId, body, createdAt];
}

class TodoCard extends Equatable {
  const TodoCard({
    required this.id,
    required this.title,
    this.description = '',
    this.createdAt,
    this.dueAt,
    this.completed = false,
    this.archived = false,
    this.labels = const [],
    this.checklist = const [],
    this.participantIds = const [],
    this.attachments = const [],
    this.comments = const [],
    this.calendarEventId,
    this.calendarTime,
  });

  final String id;
  final String title;
  final String description;
  final DateTime? createdAt;
  final DateTime? dueAt;
  final bool completed;
  final bool archived;
  final List<TodoLabel> labels;
  final List<TodoCheckItem> checklist;
  final List<int> participantIds;
  final List<TodoAttachment> attachments;
  final List<TodoComment> comments;
  final String? calendarEventId;
  final String? calendarTime;

  bool get fromCalendar => calendarEventId != null;
  int get serverId => int.tryParse(id) ?? 0;
  int get checklistDone => checklist.where((i) => i.done).length;

  TodoCard copyWith({
    String? title,
    String? description,
    DateTime? Function()? dueAt,
    bool? completed,
    bool? archived,
    List<TodoLabel>? labels,
    List<TodoCheckItem>? checklist,
    List<int>? participantIds,
  }) => TodoCard(
    id: id,
    title: title ?? this.title,
    description: description ?? this.description,
    createdAt: createdAt,
    dueAt: dueAt == null ? this.dueAt : dueAt(),
    completed: completed ?? this.completed,
    archived: archived ?? this.archived,
    labels: labels ?? this.labels,
    checklist: checklist ?? this.checklist,
    participantIds: participantIds ?? this.participantIds,
    attachments: attachments,
    comments: comments,
    calendarEventId: calendarEventId,
    calendarTime: calendarTime,
  );

  @override
  List<Object?> get props => [
    id,
    title,
    description,
    createdAt,
    dueAt,
    completed,
    archived,
    labels,
    checklist,
    participantIds,
    attachments,
    comments,
    calendarEventId,
    calendarTime,
  ];
}

class TodoColumn extends Equatable {
  const TodoColumn({
    required this.id,
    required this.title,
    this.color = '',
    this.collapsed = false,
    this.archived = false,
    this.cards = const [],
  });

  final int id;
  final String title;
  final String color;
  final bool collapsed;
  final bool archived;
  final List<TodoCard> cards;

  List<TodoCard> get activeCards => [
    for (final c in cards)
      if (!c.archived) c,
  ];

  TodoColumn copyWith({
    String? title,
    bool? collapsed,
    bool? archived,
    List<TodoCard>? cards,
  }) => TodoColumn(
    id: id,
    title: title ?? this.title,
    color: color,
    collapsed: collapsed ?? this.collapsed,
    archived: archived ?? this.archived,
    cards: cards ?? this.cards,
  );

  @override
  List<Object?> get props => [id, title, color, collapsed, archived, cards];
}

class TodoBoard extends Equatable {
  const TodoBoard({
    required this.id,
    this.title = '',
    this.visibility = 'personal',
    this.color,
    this.role,
    this.backgroundPath,
    this.labels = const [],
    this.columns = const [],
  });

  final int id;
  final String title;
  final String visibility;
  final String? color;
  final String? role;
  final String? backgroundPath;
  final List<TodoLabel> labels;
  final List<TodoColumn> columns;

  List<TodoColumn> get activeColumns => [
    for (final c in columns)
      if (!c.archived) c,
  ];

  List<TodoColumn> get archivedColumns => [
    for (final c in columns)
      if (c.archived) c,
  ];

  TodoBoard copyWith({
    String? title,
    String? role,
    String? backgroundPath,
    List<TodoColumn>? columns,
  }) => TodoBoard(
    id: id,
    title: title ?? this.title,
    visibility: visibility,
    color: color,
    role: role ?? this.role,
    backgroundPath: backgroundPath ?? this.backgroundPath,
    labels: labels,
    columns: columns ?? this.columns,
  );

  @override
  List<Object?> get props => [
    id,
    title,
    visibility,
    color,
    role,
    backgroundPath,
    labels,
    columns,
  ];
}

class TodoBoardSummary extends Equatable {
  const TodoBoardSummary({
    required this.id,
    this.title = '',
    this.visibility = 'personal',
    this.color,
    this.backgroundPath,
    this.role,
  });

  final int id;
  final String title;
  final String visibility;
  final String? color;
  final String? backgroundPath;
  final String? role;

  String get displayTitle => title.trim().isEmpty ? 'Доска $id' : title;

  TodoBoardSummary withTitle(String value) => TodoBoardSummary(
    id: id,
    title: value,
    visibility: visibility,
    color: color,
    backgroundPath: backgroundPath,
    role: role,
  );

  @override
  List<Object?> get props => [
    id,
    title,
    visibility,
    color,
    backgroundPath,
    role,
  ];
}

class TodoBoardsList {
  const TodoBoardsList({
    this.items = const [],
    this.currentId,
    this.lastSelectedId,
  });

  final List<TodoBoardSummary> items;
  final int? currentId;
  final int? lastSelectedId;
}

class TodoInvite extends Equatable {
  const TodoInvite({
    required this.id,
    required this.boardId,
    required this.boardTitle,
    required this.role,
    required this.status,
  });

  final int id;
  final int boardId;
  final String boardTitle;
  final String role;
  final String status;

  bool get pending => status.trim().toLowerCase() == 'pending';

  @override
  List<Object?> get props => [id, boardId, boardTitle, role, status];
}

class TodoMember extends Equatable {
  const TodoMember({required this.userId, required this.role});

  final int userId;
  final String role;

  bool get isOwner => role == 'owner';

  @override
  List<Object?> get props => [userId, role];
}

class TodoPerson extends Equatable {
  const TodoPerson({
    required this.id,
    this.name = '',
    this.email = '',
    this.position = '',
    this.unavailable = false,
  });

  final int id;
  final String name;
  final String email;
  final String position;
  final bool unavailable;

  String get label {
    if (name.trim().isNotEmpty) return name.trim();
    if (email.trim().isNotEmpty) return email.trim();
    return 'Участник №$id';
  }

  @override
  List<Object?> get props => [id, name, email, position, unavailable];
}

class TodoCalendarStatus {
  const TodoCalendarStatus({required this.connected, this.detail});

  final bool connected;
  final String? detail;
}

class TodoCalendarEvent extends Equatable {
  const TodoCalendarEvent({
    required this.id,
    required this.start,
    this.end,
    this.subject = '',
    this.body = '',
  });

  final String id;
  final DateTime start;
  final DateTime? end;
  final String subject;
  final String body;

  String get title => subject.trim().isEmpty ? 'Событие' : subject.trim();
  DateTime get effectiveEnd => end ?? start.add(const Duration(hours: 1));

  @override
  List<Object?> get props => [id, start, end, subject, body];
}

class TodoBoardDraft {
  const TodoBoardDraft({
    required this.title,
    this.shared = false,
    this.color,
    this.memberIds = const [],
    this.addInstantly = true,
  });

  final String title;
  final bool shared;
  final String? color;
  final List<int> memberIds;
  final bool addInstantly;
}

class TodoEventDraft {
  const TodoEventDraft({
    required this.subject,
    required this.start,
    required this.end,
    this.body = '',
  });

  final String subject;
  final DateTime start;
  final DateTime end;
  final String body;
}

class TodoCardPatch {
  const TodoCardPatch({
    this.title,
    this.description,
    this.columnId,
    this.position,
    this.dueAt,
    this.completed,
    this.archived,
    this.labelIds,
    this.participantIds,
  });

  final String? title;
  final String? description;
  final int? columnId;
  final int? position;
  final DateTime? Function()? dueAt;
  final bool? completed;
  final bool? archived;
  final List<int>? labelIds;
  final List<int>? participantIds;
}

class TodoColumnPatch {
  const TodoColumnPatch({this.title, this.collapsed, this.archived});

  final String? title;
  final bool? collapsed;
  final bool? archived;
}

class TodoLocalFile {
  const TodoLocalFile({
    required this.path,
    required this.name,
    required this.size,
  });

  final String path;
  final String name;
  final int size;
}

class TodoExport {
  const TodoExport({required this.name, required this.bytes});

  final String name;
  final List<int> bytes;
}
