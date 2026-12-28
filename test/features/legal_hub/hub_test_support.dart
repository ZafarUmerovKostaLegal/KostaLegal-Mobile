import 'dart:convert';
import 'dart:typed_data';

import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_layout.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_logic.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_models.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_repository.dart';

User hubUser([String position = 'Associate']) => User(
  id: 7,
  email: 'me@example.test',
  displayName: 'Мария Светлова',
  role: 'Сотрудник',
  position: position,
);

const me = HubPerson(id: 7, name: 'Мария Светлова', lead: true);
const boris = HubPerson(id: 8, name: 'Борис Лесной');
const vera = HubPerson(id: 9, name: 'Вера Озёрная');
const guest = HubPerson(id: 30, name: 'Гость Новый');

DateTime hubDay(int days) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + days);
}

HubTask hubTask(
  String id, {
  String column = 'todo',
  String? status,
  List<HubPerson> assignees = const [me],
  List<HubReviewer> reviewers = const [HubReviewer(8)],
  DateTime? due,
  HubPriority priority = HubPriority.normal,
  bool archived = false,
  bool important = false,
  String projectId = 'p1',
}) => HubTask(
  id: id,
  title: 'Задача $id',
  status: status ?? column,
  boardColumn: column,
  assignees: assignees,
  reviewers: reviewers,
  dueOn: due,
  priority: priority,
  archived: archived,
  important: important,
  projectId: projectId,
  project: 'Сделка Альфа',
);

class FakeHubRepository implements HubRepository {
  List<HubTask> rows = [];
  final details = <String, HubDetail>{};
  final calls = <String>[];
  Object? problem;
  Object? teamProblem;
  Object? boardProblem;
  HubLayout layoutRow = const HubLayout();
  List<HubColumn> columnRows = hubColumns;
  HubArchive archiveResult = const HubArchive();
  Object? uploadProblem;
  int loads = 0;
  int days = 0;
  HubDraft? draft;
  HubPatch? lastPatch;
  HubDay dayResult = (people: const [], timeDenied: false);
  List<HubTeam> teamRows = const [
    HubTeam(
      id: 't1',
      name: 'Корпоративная практика',
      members: [me, boris, vera],
      canManage: true,
    ),
  ];
  HubStats statsResult = const HubStats(
    totals: HubTotals(open: 12, overdue: 3),
    people: {8: HubLoad(open: 4, overdue: 1)},
    projects: [
      HubProject(
        id: 'p1',
        name: 'Сделка Альфа',
        stage: HubStage.progress,
        total: 4,
        done: 1,
        overdue: 2,
      ),
    ],
  );

  void _check() {
    if (problem case final problem?) throw problem;
  }

  void add(HubTask task, {Set<HubAction> actions = const {}}) {
    rows = [...rows, task];
    details[task.id] = HubDetail(task: task, actions: actions);
  }

  HubDetail _with(
    String id, {
    HubTask? task,
    List<HubComment>? comments,
    List<HubFile>? files,
    List<HubCheck>? checks,
    Set<HubAction>? actions,
    String createdId = '',
  }) {
    final old = details[id]!;
    final next = HubDetail(
      task: task ?? old.task,
      comments: comments ?? old.comments,
      files: files ?? old.files,
      checks: checks ?? old.checks,
      history: old.history,
      actions: actions ?? old.actions,
      createdId: createdId,
    );
    details[id] = next;
    rows = [for (final row in rows) row.id == id ? next.task : row];
    return actions == null ? next.withActions(null) : next;
  }

  @override
  Future<List<HubTask>> tasks() async {
    loads++;
    _check();
    return rows;
  }

  @override
  Future<HubBoard> board() async {
    if (boardProblem case final problem?) throw problem;
    return (columns: columnRows, layout: layoutRow);
  }

  @override
  Future<HubLayout> saveLayout(HubLayout layout) async {
    calls.add('layout');
    _check();
    return layoutRow = layout;
  }

  @override
  Future<List<HubColumn>> saveColumns(List<HubColumn> columns) async {
    calls.add('columns');
    _check();
    return columnRows = columns;
  }

  @override
  Future<HubArchive> archive(String id, HubFile file) async {
    calls.add('archive $id ${file.id}');
    _check();
    return archiveResult;
  }

  @override
  Future<HubContent> archiveEntry(
    String id,
    HubFile file,
    HubArchiveEntry entry,
  ) async {
    calls.add('entry ${entry.index}');
    _check();
    return (name: entry.name, bytes: Uint8List.fromList(utf8.encode('%PDF-')));
  }

  @override
  Future<List<HubTeam>> teams() async {
    if (teamProblem case final problem?) throw problem;
    return teamRows;
  }

  @override
  Future<HubStats> stats() async => statsResult;

  @override
  Future<List<HubMatter>> matters() async => const [
    HubMatter(id: 'p1', name: 'Сделка Альфа', client: 'ООО «Ромашка»'),
    HubMatter(id: 'p2', name: 'Спор Бета'),
  ];

  @override
  Future<List<HubPerson>> colleagues() async => const [me, boris, vera, guest];

  @override
  Future<HubDay> day(DateTime day) async {
    days++;
    calls.add('day ${hubYmd(day)}');
    _check();
    return dayResult;
  }

  @override
  Future<HubTask> create(HubDraft draft) async {
    _check();
    this.draft = draft;
    final task = HubTask(
      id: 'new',
      title: draft.title,
      assignees: draft.assignees,
      boardColumn: 'todo',
    );
    add(task);
    return task;
  }

  @override
  Future<HubDetail> detail(String id) async {
    _check();
    return details[id]!;
  }

  @override
  Future<HubTask> patch(String id, HubPatch patch) async {
    _check();
    lastPatch = patch;
    final old = details[id]!.task;
    return _with(
      id,
      task: switch (patch) {
        HubMovePatch(:final column) => hubTask(id, column: column),
        HubFlagsPatch(:final archived, :final important) => hubTask(
          id,
          archived: archived ?? old.archived,
          important: important ?? old.important,
        ),
        HubAssigneesPatch(:final people) => hubTask(id, assignees: people),
        _ => old,
      },
    ).task;
  }

  @override
  Future<HubDetail> act(
    String id,
    HubAction action, {
    String comment = '',
    int? userId,
  }) async {
    calls.add('${action.name} "$comment" $userId');
    _check();
    final column = switch (action) {
      HubAction.take => 'progress',
      HubAction.submit => 'associate',
      HubAction.returned => 'changes',
      HubAction.approve => 'done',
      HubAction.complete => 'completed',
      HubAction.reassign => 'todo',
    };
    return _with(
      id,
      task: hubTask(id, column: column),
      actions: action == HubAction.take
          ? {HubAction.submit, HubAction.reassign}
          : const {},
    );
  }

  @override
  Future<HubDetail> remind(String id) async {
    calls.add('remind $id');
    _check();
    return _with(id);
  }

  @override
  Future<HubDetail> comment(String id, String text) async {
    _check();
    calls.add('comment $text');
    return _with(
      id,
      createdId: 'c1',
      comments: [
        ...details[id]!.comments,
        HubComment(id: 'c1', text: text, author: 'Мария', authorId: 7),
      ],
    );
  }

  @override
  Future<HubDetail> upload(
    String id,
    List<HubLocalFile> files, {
    String checkId = '',
    String commentId = '',
  }) async {
    if (uploadProblem case final problem?) throw problem;
    calls.add('upload ${files.length} "$checkId" "$commentId"');
    return _with(
      id,
      files: [
        ...details[id]!.files,
        for (final file in files)
          HubFile(
            id: 'f-${file.name}',
            name: file.name,
            checkId: checkId,
            commentId: commentId,
          ),
      ],
    );
  }

  @override
  Future<void> deleteFile(String id, String fileId) async {
    calls.add('delete $fileId');
    _check();
    _with(
      id,
      files: [
        for (final file in details[id]!.files)
          if (file.id != fileId) file,
      ],
    );
  }

  @override
  Future<HubContent> download(String id, HubFile file) async {
    _check();
    return (name: file.name, bytes: Uint8List.fromList(utf8.encode('%PDF-')));
  }

  @override
  Future<HubDetail> addCheck(String id, String label) async {
    _check();
    return _with(
      id,
      checks: [
        ...details[id]!.checks,
        HubCheck(id: 'k-$label', label: label),
      ],
    );
  }

  @override
  Future<HubDetail> patchCheck(
    String id,
    String checkId, {
    bool? done,
    String? label,
  }) async => _with(
    id,
    checks: [
      for (final check in details[id]!.checks)
        check.id == checkId
            ? HubCheck(
                id: checkId,
                label: label ?? check.label,
                done: done ?? check.done,
                notes: check.notes,
              )
            : check,
    ],
  );

  @override
  Future<HubDetail> deleteCheck(String id, String checkId) async =>
      _with(id, checks: const []);

  @override
  Future<HubDetail> addNote(String id, String checkId, String text) async =>
      _with(
        id,
        checks: [
          for (final check in details[id]!.checks)
            HubCheck(
              id: check.id,
              label: check.label,
              notes: [HubNote('n1', text)],
            ),
        ],
      );

  @override
  Future<HubDetail> deleteNote(
    String id,
    String checkId,
    String noteId,
  ) async => _with(
    id,
    checks: [
      for (final check in details[id]!.checks)
        HubCheck(id: check.id, label: check.label),
    ],
  );

  @override
  Future<void> grantAccess(
    String teamId,
    HubPerson person,
    DateTime until,
  ) async {
    calls.add('grant $teamId ${person.id} ${hubYmd(until)}');
    _check();
  }

  @override
  Future<void> revokeAccess(String teamId, String grantId) async {
    calls.add('revoke $teamId $grantId');
    _check();
  }
}

const hubOffline = ServerException('Нет связи');
