import '../../../core/text/keyboard_layout.dart';
import '../../../core/auth/org_roles.dart';
import '../../auth/domain/entities/user.dart';
import 'hub_models.dart';

const hubTitleLimit = 500;
const hubTextLimit = 8000;
const hubFileLimit = 15 * 1024 * 1024;
const hubArchiveLimit = 50 * 1024 * 1024;
const hubPeopleLimit = 10;
const hubDailyRank = 5;

const hubColumns = <HubColumn>[
  (id: 'todo', label: 'К выполнению'),
  (id: 'progress', label: 'В работе'),
  (id: 'waitClient', label: 'Ожидание клиента'),
  (id: 'waitGov', label: 'Ожидание госорганов'),
  (id: 'hold', label: 'На паузе'),
  (id: 'associate', label: 'Проверка ассоциата'),
  (id: 'partner', label: 'Согласование партнёра'),
  (id: 'changes', label: 'Нужны правки'),
  (id: 'done', label: 'Утверждено'),
  (id: 'completed', label: 'Завершено'),
];

const _finished = {'done', 'completed'};
const _review = {
  'associate',
  'partner',
  'pending_review',
  'in_review',
  'reviewing',
};
const _archives = ['zip', 'rar', '7z', 'tar', 'gz'];
const _archiveNames = {..._archives, 'tgz'};

String hubYmd(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${_two(day.month)}-${_two(day.day)}';

String hubDate(DateTime? day) =>
    day == null ? '—' : '${_two(day.day)}.${_two(day.month)}.${day.year}';

String hubMoment(DateTime? at) =>
    at == null ? '—' : '${hubDate(at)} ${hubClock(at)}';

String hubClock(DateTime at) => '${_two(at.hour)}:${_two(at.minute)}';

String _two(int value) => value.toString().padLeft(2, '0');

String hubHours(double hours) =>
    hours.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

int hubDaysLeft(DateTime day, DateTime now) => DateTime.utc(
  day.year,
  day.month,
  day.day,
).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

String hubDueText(DateTime day, DateTime now) {
  final left = hubDaysLeft(day, now);
  if (left < 0) return 'просрочено ${-left} д';
  return left == 0 ? 'сегодня' : 'ещё $left д';
}

String hubColumnOf(HubTask task) {
  if (task.boardColumn.isNotEmpty) return task.boardColumn;
  return switch (task.status) {
    'wait' || 'waiting_external' => 'waitGov',
    'changes_required' => 'changes',
    'in_progress' => 'progress',
    'pending_review' || 'in_review' || 'reviewing' => 'associate',
    'progress' || 'associate' || 'partner' || 'changes' => task.status,
    _ => 'todo',
  };
}

String? hubStatusOf(String column) => switch (column) {
  'waitClient' || 'waitGov' || 'hold' => 'wait',
  'todo' || 'progress' || 'changes' => column,
  _ => null,
};

String hubColumnLabel(String id, List<HubColumn> columns) =>
    columns.where((column) => column.id == id).firstOrNull?.label ??
    'Своя колонка';

bool hubFinished(HubTask task) => _finished.contains(hubColumnOf(task));

bool hubInReview(HubTask task) =>
    !hubFinished(task) && _review.contains(task.status);

bool hubLate(HubTask task, DateTime now) {
  final due = task.dueOn;
  return !hubFinished(task) && due != null && hubDaysLeft(due, now) < 0;
}

bool isHubAssignee(HubTask task, int? userId) =>
    task.assignees.any((person) => person.id == userId);

bool isHubReviewer(HubTask task, int? userId) =>
    task.reviewers.any((person) => person.id == userId);

List<HubTask> hubQueue(List<HubTask> tasks, int? userId) => [
  for (final task in tasks)
    if (!task.archived && hubInReview(task) && isHubReviewer(task, userId))
      task,
];

int hubAwaitingMe(List<HubTask> tasks, int? userId) => hubQueue(tasks, userId)
    .where(
      (task) => task.reviewers.any(
        (person) => person.id == userId && !person.approved,
      ),
    )
    .length;

enum HubFocus {
  all('Все'),
  late('Просроченные'),
  urgent('Срочные'),
  archive('Архив');

  const HubFocus(this.label);

  final String label;
}

List<HubTask> hubVisible(
  List<HubTask> tasks, {
  required DateTime now,
  HubFocus focus = HubFocus.all,
  String search = '',
}) {
  final variants = searchVariants(search);
  return [
    for (final task in tasks)
      if (task.archived == (focus == HubFocus.archive) &&
          switch (focus) {
            HubFocus.late => hubLate(task, now),
            HubFocus.urgent =>
              task.priority == HubPriority.high && !hubFinished(task),
            _ => true,
          } &&
          _matches(task, variants))
        task,
  ];
}

bool _matches(HubTask task, List<String> variants) {
  if (variants.isEmpty) return true;
  final text = normalizeOrgRoleKey(
    [
      task.title,
      task.project,
      for (final person in task.assignees) person.name,
    ].join(' '),
  );
  return variants.any(
    (variant) => normalizeOrgRoleKey(variant).split(' ').every(text.contains),
  );
}

String hubProjectKey(HubTask task) {
  if (task.projectId.isNotEmpty) return task.projectId;
  final label = task.project.toLowerCase();
  return label.isEmpty ? '—' : label;
}

typedef HubGroup = ({String id, String label, List<HubTask> tasks});

int _byDue(HubTask a, HubTask b) {
  final (x, y) = (a.dueOn, b.dueOn);
  if (x == null || y == null) {
    return (x == null ? 1 : 0) - (y == null ? 1 : 0);
  }
  return x.compareTo(y);
}

List<HubGroup> hubByColumn(
  List<HubTask> tasks,
  List<HubColumn> columns,
  DateTime now,
) {
  final groups = <String, List<HubTask>>{};
  for (final task in tasks) {
    groups.putIfAbsent(hubColumnOf(task), () => []).add(task);
  }
  int rank(HubTask task) => hubLate(task, now)
      ? 0
      : task.priority == HubPriority.high
      ? 1
      : 2;
  for (final rows in groups.values) {
    rows.sort((a, b) {
      final order = rank(a) - rank(b);
      return order == 0 ? _byDue(a, b) : order;
    });
  }
  final known = {for (final column in columns) column.id};
  return [
    for (final column in columns)
      if (groups[column.id] case final rows?)
        (id: column.id, label: column.label, tasks: rows),
    for (final entry in groups.entries)
      if (!known.contains(entry.key))
        (id: entry.key, label: 'Своя колонка', tasks: entry.value),
  ];
}

List<HubGroup> hubByDue(List<HubTask> tasks, DateTime now) {
  const labels = [
    'Просрочено',
    'Сегодня',
    'Завтра',
    'На этой неделе',
    'Позже',
    'Без срока',
  ];
  int bucket(HubTask task) {
    final due = task.dueOn;
    if (due == null) return 5;
    final left = hubDaysLeft(due, now);
    if (left < 0) return 0;
    if (left <= 1) return left + 1;
    return left <= 7 ? 3 : 4;
  }

  final sorted = [...tasks]..sort(_byDue);
  return [
    for (final (index, label) in labels.indexed)
      if (sorted.where((task) => bucket(task) == index).toList() case final rows
          when rows.isNotEmpty)
        (id: 'due-$index', label: label, tasks: rows),
  ];
}

List<HubColumn> hubMoves(HubTask task, List<HubColumn> columns) {
  if (hubFinished(task)) return const [];
  final current = hubColumnOf(task);
  return [
    for (final column in columns)
      if (column.id != current &&
          !_finished.contains(column.id) &&
          !_review.contains(column.id))
        column,
  ];
}

typedef HubReminder = ({bool reviewer, int count});

HubReminder? hubReminder(HubTask task, int? userId) {
  if (hubFinished(task) || task.archived) return null;
  final review = _review.contains(task.status);
  final people = {
    if (review)
      for (final person in task.reviewers)
        if (!person.approved) person.id,
    if (!review)
      for (final person in task.assignees) person.id,
  }..remove(userId);
  return people.isEmpty ? null : (reviewer: review, count: people.length);
}

HubAction? hubMainAction(Set<HubAction> actions) {
  for (final action in [HubAction.complete, HubAction.take, HubAction.submit]) {
    if (actions.contains(action)) return action;
  }
  return actions.contains(HubAction.approve) &&
          actions.contains(HubAction.returned)
      ? HubAction.approve
      : null;
}

bool hubEarlyApproval(Set<HubAction> actions) =>
    actions.contains(HubAction.approve) &&
    !actions.contains(HubAction.returned);

String hubActionLabel(HubAction action, Set<HubAction> actions) =>
    switch (action) {
      HubAction.take => 'Взять в работу',
      HubAction.submit => 'На проверку',
      HubAction.returned => 'Вернуть на доработку',
      HubAction.approve =>
        hubEarlyApproval(actions) ? 'Утвердить сразу' : 'Утвердить',
      HubAction.complete => 'Завершить задачу',
      HubAction.reassign => 'Сменить исполнителя',
    };

String hubActionHint(HubAction action, HubTask task, Set<HubAction> actions) =>
    switch (action) {
      HubAction.take => 'Коллеги увидят, что задача в работе.',
      HubAction.submit when task.reviewers.isEmpty =>
        'Работа готова? Выберите, кто её проверит.',
      HubAction.submit =>
        'Работа готова? Проверяющий получит уведомление и посмотрит результат.',
      HubAction.returned =>
        'Напишите, что исправить. Задача вернётся исполнителю.',
      HubAction.approve when hubEarlyApproval(actions) =>
        'Задача будет утверждена сразу, без отправки на проверку.',
      HubAction.approve => 'Подтвердите, что замечаний нет.',
      HubAction.complete => 'Результат уже у клиента? Завершите задачу.',
      HubAction.reassign when task.assignees.length > 1 =>
        'Один из ответственных передаст своё место другому сотруднику.',
      HubAction.reassign =>
        'Задача вернётся в «К выполнению», новый исполнитель получит '
            'уведомление.',
    };

int? hubLeaving(HubTask task, int? userId) =>
    isHubAssignee(task, userId) ? userId : task.assignees.firstOrNull?.id;

List<HubPerson> hubMates(List<HubTeam> teams) {
  final byId = <int, HubPerson>{};
  for (final team in teams) {
    for (final person in [
      ...team.members,
      for (final grant in team.grants) grant.person,
    ]) {
      final known = byId[person.id];
      if (known == null || known.name.isEmpty) byId[person.id] = person;
    }
  }
  return byId.values.toList()..sort(
    (a, b) =>
        normalizeOrgRoleKey(a.name).compareTo(normalizeOrgRoleKey(b.name)),
  );
}

String hubPersonName(int id, List<HubPerson> people, {String known = ''}) {
  if (known.isNotEmpty) return known;
  final name = people.where((person) => person.id == id).firstOrNull?.name;
  return name == null || name.isEmpty ? 'Сотрудник №$id' : name;
}

int hubRank(String? role, [String? position]) {
  if (isPartnerOrgRole(role, position)) return 0;
  final text = normalizeOrgRoleKey(
    (position ?? '').trim().isEmpty ? role : position,
  );
  if (text.contains('counsel') || text.contains('советник')) return 1;
  if (text.contains('trainee') || text.contains('стажер')) return 8;
  if (text.contains('junior')) return 7;
  if (text.contains('contracts manager')) return 6;
  if (text.contains('senior') && text.contains('associate')) return 2;
  if (text.contains('level ii') || text.contains('level 2')) return 3;
  if (text.contains('level i') || text.contains('level 1')) return 4;
  if (text.contains('associate') || text == 'юрист') return 5;
  return 5000;
}

bool canSeeHubDay(User? user) =>
    user != null && hubRank(user.role, user.position) <= hubDailyRank;

String? hubDraftProblem(HubDraft draft) {
  if (draft.title.trim().isEmpty) return 'Укажите название';
  if (draft.matter == null) return 'Выберите проект';
  if (draft.assignees.isEmpty) return 'Выберите ответственного';
  if (draft.dueOn == null) return 'Укажите срок клиента';
  return null;
}

String? hubFileProblem(HubLocalFile file) {
  if (file.size == 0) return 'Файл «${file.name}» пустой';
  final archive = _archives.contains(file.name.split('.').last.toLowerCase());
  final limit = archive ? hubArchiveLimit : hubFileLimit;
  return file.size > limit
      ? 'Файл «${file.name}» больше ${limit ~/ (1024 * 1024)} МБ'
      : null;
}

String hubEventLabel(String kind) => switch (kind) {
  'created' => 'Задача создана',
  'started' => 'Работа начата',
  'review' => 'Отправлено на проверку',
  'file' => 'Файл добавлен',
  'comment' => 'Комментарий добавлен',
  'taken' => 'Принята в работу',
  'submitted' => 'Отправлена на проверку',
  'returned' => 'Возвращена на доработку',
  'approved' => 'Работа принята',
  'accepted' => 'Проверяющий принял работу',
  'reminded' => 'Напоминание',
  'completed' => 'Задача завершена',
  'reassigned' => 'Передана другому исполнителю',
  'edited' => 'Задача изменена',
  _ => 'Действие с задачей',
};

bool hubEventHasText(String kind) => const {
  'file',
  'comment',
  'returned',
  'edited',
  'reassigned',
}.contains(kind);

List<HubDayPerson> sortHubDay(List<HubDayPerson> people) =>
    [...people]..sort((a, b) {
      final hours = b.hours.compareTo(a.hours);
      if (hours != 0) return hours;
      final events = b.events.length - a.events.length;
      return events != 0
          ? events
          : normalizeOrgRoleKey(a.name).compareTo(normalizeOrgRoleKey(b.name));
    });

bool isHubArchive(String name) =>
    name.contains('.') &&
    _archiveNames.contains(name.split('.').last.toLowerCase());

String hubFileSize(int bytes) {
  if (bytes < 1024) return '$bytes Б';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} КБ';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} МБ';
}
