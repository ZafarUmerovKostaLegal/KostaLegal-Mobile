import 'dart:typed_data';

import 'package:equatable/equatable.dart';

enum HubPriority {
  high('Высокий'),
  normal('Средний'),
  low('Низкий');

  const HubPriority(this.label);

  final String label;
}

enum HubStage {
  todo('К работе'),
  progress('В работе'),
  wait('Ожидание'),
  review('Проверка'),
  changes('Доработка'),
  done('Готово');

  const HubStage(this.label);

  final String label;
}

enum HubAction { take, submit, approve, complete, reassign, returned }

class HubPerson extends Equatable {
  const HubPerson({
    required this.id,
    required this.name,
    this.email = '',
    this.code = '',
    this.lead = false,
  });

  final int id;
  final String name;
  final String email;
  final String code;
  final bool lead;

  @override
  List<Object?> get props => [id, name, email, code, lead];
}

class HubReviewer extends Equatable {
  const HubReviewer(this.id, {this.approved = false});

  final int id;
  final bool approved;

  @override
  List<Object?> get props => [id, approved];
}

class HubTask extends Equatable {
  const HubTask({
    required this.id,
    required this.title,
    this.status = 'todo',
    this.boardColumn = '',
    this.priority = HubPriority.normal,
    this.projectId = '',
    this.project = '',
    this.instructions = '',
    this.assignees = const [],
    this.reviewers = const [],
    this.createdBy,
    this.dueOn,
    this.internalOn,
    this.reviewOn,
    this.important = false,
    this.approval = false,
    this.archived = false,
    this.commentCount = 0,
    this.fileCount = 0,
    this.checkTotal = 0,
    this.checkDone = 0,
  });

  final String id;
  final String title;
  final String status;
  final String boardColumn;
  final HubPriority priority;
  final String projectId;
  final String project;
  final String instructions;
  final List<HubPerson> assignees;
  final List<HubReviewer> reviewers;
  final int? createdBy;
  final DateTime? dueOn;
  final DateTime? internalOn;
  final DateTime? reviewOn;
  final bool important;
  final bool approval;
  final bool archived;
  final int commentCount;
  final int fileCount;
  final int checkTotal;
  final int checkDone;

  @override
  List<Object?> get props => [
    id,
    title,
    status,
    boardColumn,
    priority,
    projectId,
    project,
    instructions,
    assignees,
    reviewers,
    createdBy,
    dueOn,
    internalOn,
    reviewOn,
    important,
    approval,
    archived,
    commentCount,
    fileCount,
    checkTotal,
    checkDone,
  ];
}

class HubFile extends Equatable {
  const HubFile({
    required this.id,
    required this.name,
    this.size = '',
    this.createdAt,
    this.checkId = '',
    this.commentId = '',
  });

  final String id;
  final String name;
  final String size;
  final DateTime? createdAt;
  final String checkId;
  final String commentId;

  @override
  List<Object?> get props => [id, name, size, createdAt, checkId, commentId];
}

class HubComment extends Equatable {
  const HubComment({
    required this.id,
    required this.text,
    required this.author,
    this.authorId,
    this.createdAt,
  });

  final String id;
  final String text;
  final String author;
  final int? authorId;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [id, text, author, authorId, createdAt];
}

class HubNote extends Equatable {
  const HubNote(this.id, this.text);

  final String id;
  final String text;

  @override
  List<Object?> get props => [id, text];
}

class HubCheck extends Equatable {
  const HubCheck({
    required this.id,
    required this.label,
    this.done = false,
    this.notes = const [],
  });

  final String id;
  final String label;
  final bool done;
  final List<HubNote> notes;

  @override
  List<Object?> get props => [id, label, done, notes];
}

class HubEvent extends Equatable {
  const HubEvent({
    required this.id,
    required this.kind,
    this.actor = '',
    this.text = '',
    this.at,
    this.task = '',
    this.taskId = '',
    this.project = '',
  });

  final String id;
  final String kind;
  final String actor;
  final String text;
  final DateTime? at;
  final String task;
  final String taskId;
  final String project;

  @override
  List<Object?> get props => [id, kind, actor, text, at, task, taskId, project];
}

class HubDetail extends Equatable {
  const HubDetail({
    required this.task,
    this.comments = const [],
    this.files = const [],
    this.checks = const [],
    this.history = const [],
    this.actions,
    this.createdId = '',
    this.uploadNotes = const [],
  });

  final HubTask task;
  final List<HubComment> comments;
  final List<HubFile> files;
  final List<HubCheck> checks;
  final List<HubEvent> history;
  final Set<HubAction>? actions;
  final String createdId;
  final List<String> uploadNotes;

  HubDetail withActions(Set<HubAction>? value) => HubDetail(
    task: task,
    comments: comments,
    files: files,
    checks: checks,
    history: history,
    actions: value,
    createdId: createdId,
    uploadNotes: uploadNotes,
  );

  @override
  List<Object?> get props => [
    task,
    comments,
    files,
    checks,
    history,
    actions,
    createdId,
    uploadNotes,
  ];
}

class HubGrant extends Equatable {
  const HubGrant({
    required this.id,
    required this.person,
    this.expiresOn,
    this.grantedBy = '',
  });

  final String id;
  final HubPerson person;
  final DateTime? expiresOn;
  final String grantedBy;

  @override
  List<Object?> get props => [id, person, expiresOn, grantedBy];
}

class HubTeam extends Equatable {
  const HubTeam({
    required this.id,
    required this.name,
    this.partnerId,
    this.members = const [],
    this.grants = const [],
    this.canManage = false,
  });

  final String id;
  final String name;
  final int? partnerId;
  final List<HubPerson> members;
  final List<HubGrant> grants;
  final bool canManage;

  @override
  List<Object?> get props => [id, name, partnerId, members, grants, canManage];
}

class HubTotals extends Equatable {
  const HubTotals({
    this.open = 0,
    this.overdue = 0,
    this.dueWeek = 0,
    this.review = 0,
    this.changes = 0,
    this.done30 = 0,
    this.returned30 = 0,
  });

  final int open;
  final int overdue;
  final int dueWeek;
  final int review;
  final int changes;
  final int done30;
  final int returned30;

  @override
  List<Object?> get props => [
    open,
    overdue,
    dueWeek,
    review,
    changes,
    done30,
    returned30,
  ];
}

class HubLoad extends Equatable {
  const HubLoad({
    this.open = 0,
    this.overdue = 0,
    this.review = 0,
    this.done30 = 0,
  });

  final int open;
  final int overdue;
  final int review;
  final int done30;

  @override
  List<Object?> get props => [open, overdue, review, done30];
}

class HubProject extends Equatable {
  const HubProject({
    required this.id,
    required this.name,
    required this.stage,
    this.total = 0,
    this.done = 0,
    this.overdue = 0,
    this.stages = const {},
    this.nextDue,
  });

  final String id;
  final String name;
  final HubStage stage;
  final int total;
  final int done;
  final int overdue;
  final Map<HubStage, int> stages;
  final DateTime? nextDue;

  @override
  List<Object?> get props => [
    id,
    name,
    stage,
    total,
    done,
    overdue,
    stages,
    nextDue,
  ];
}

class HubStats extends Equatable {
  const HubStats({
    this.totals = const HubTotals(),
    this.people = const {},
    this.projects = const [],
  });

  final HubTotals totals;
  final Map<int, HubLoad> people;
  final List<HubProject> projects;

  @override
  List<Object?> get props => [totals, people, projects];
}

class HubMatter extends Equatable {
  const HubMatter({required this.id, required this.name, this.client = ''});

  final String id;
  final String name;
  final String client;

  String get label => client.isEmpty ? name : '$name · $client';

  @override
  List<Object?> get props => [id, name, client];
}

class HubTimeEntry extends Equatable {
  const HubTimeEntry({
    required this.id,
    required this.hours,
    this.project = '',
    this.task = '',
    this.note = '',
  });

  final String id;
  final double hours;
  final String project;
  final String task;
  final String note;

  @override
  List<Object?> get props => [id, hours, project, task, note];
}

class HubDayPerson extends Equatable {
  const HubDayPerson({
    required this.id,
    this.name = '',
    this.entries = const [],
    this.events = const [],
  });

  final int id;
  final String name;
  final List<HubTimeEntry> entries;
  final List<HubEvent> events;

  double get hours => entries.fold(0, (sum, entry) => sum + entry.hours);

  bool get active => entries.isNotEmpty || events.isNotEmpty;

  @override
  List<Object?> get props => [id, name, entries, events];
}

typedef HubDay = ({List<HubDayPerson> people, bool timeDenied});

typedef HubColumn = ({String id, String label});

class HubDraft extends Equatable {
  const HubDraft({
    required this.title,
    required this.assignees,
    this.matter,
    this.dueOn,
    this.internalOn,
    this.priority = HubPriority.normal,
    this.reviewers = const [],
    this.instructions = '',
    this.approval = false,
  });

  final String title;
  final HubMatter? matter;
  final DateTime? dueOn;
  final DateTime? internalOn;
  final HubPriority priority;
  final List<HubPerson> assignees;
  final List<HubPerson> reviewers;
  final String instructions;
  final bool approval;

  @override
  List<Object?> get props => [
    title,
    matter,
    dueOn,
    internalOn,
    priority,
    assignees,
    reviewers,
    instructions,
    approval,
  ];
}

sealed class HubPatch extends Equatable {
  const HubPatch();
}

class HubTextPatch extends HubPatch {
  const HubTextPatch({this.title, this.instructions});

  final String? title;
  final String? instructions;

  @override
  List<Object?> get props => [title, instructions];
}

class HubFlagsPatch extends HubPatch {
  const HubFlagsPatch({this.priority, this.important, this.archived});

  final HubPriority? priority;
  final bool? important;
  final bool? archived;

  @override
  List<Object?> get props => [priority, important, archived];
}

class HubMatterPatch extends HubPatch {
  const HubMatterPatch(this.matter);

  final HubMatter matter;

  @override
  List<Object?> get props => [matter];
}

class HubAssigneesPatch extends HubPatch {
  const HubAssigneesPatch(this.people);

  final List<HubPerson> people;

  @override
  List<Object?> get props => [people];
}

class HubReviewersPatch extends HubPatch {
  const HubReviewersPatch(this.ids);

  final List<int> ids;

  @override
  List<Object?> get props => [ids];
}

enum HubDate {
  internal('Внутренний срок'),
  review('Срок проверки'),
  client('Срок клиента');

  const HubDate(this.label);

  final String label;
}

class HubDatePatch extends HubPatch {
  const HubDatePatch(this.kind, this.day);

  final HubDate kind;
  final DateTime? day;

  @override
  List<Object?> get props => [kind, day];
}

class HubMovePatch extends HubPatch {
  const HubMovePatch(this.column);

  final String column;

  @override
  List<Object?> get props => [column];
}

typedef HubLocalFile = ({String path, String name, int size});

typedef HubContent = ({String name, Uint8List bytes});

typedef HubArchiveEntry = ({
  int index,
  String name,
  String folder,
  int size,
  bool locked,
});

class HubArchive extends Equatable {
  const HubArchive({this.entries = const [], this.problem = ''});

  final List<HubArchiveEntry> entries;
  final String problem;

  @override
  List<Object?> get props => [entries, problem];
}
