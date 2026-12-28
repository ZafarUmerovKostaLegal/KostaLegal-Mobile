import 'package:equatable/equatable.dart';

import 'hub_logic.dart';
import 'hub_models.dart';

typedef HubSlice = ({String id, String label, int count});

const _waiting = {'waitClient', 'waitGov', 'hold'};

class HubMemberStats extends Equatable {
  const HubMemberStats({
    required this.total,
    required this.late,
    required this.review,
    required this.waiting,
    required this.dueWeek,
    required this.withReviewer,
    required this.important,
    required this.byStatus,
    required this.byPriority,
    required this.byProject,
  });

  final int total;
  final int late;
  final int review;
  final int waiting;
  final int dueWeek;
  final int withReviewer;
  final int important;
  final List<HubSlice> byStatus;
  final List<HubSlice> byPriority;
  final List<HubSlice> byProject;

  @override
  List<Object?> get props => [
    total,
    late,
    review,
    waiting,
    dueWeek,
    withReviewer,
    important,
    byStatus,
    byPriority,
    byProject,
  ];
}

List<HubTask> hubActiveTasks(Iterable<HubTask> tasks) => [
  for (final task in tasks)
    if (!task.archived && !hubFinished(task)) task,
];

bool _dueThisWeek(HubTask task, DateTime now) {
  final due = task.dueOn;
  if (due == null) return false;
  final left = hubDaysLeft(due, now);
  return left >= 0 && left <= 7;
}

HubMemberStats hubMemberStats(
  Iterable<HubTask> tasks,
  List<HubColumn> columns,
  DateTime now,
) {
  final active = hubActiveTasks(tasks);
  int count(bool Function(HubTask task) test) => active.where(test).length;
  final projects = <String, HubSlice>{};
  for (final task in active) {
    final id = hubProjectKey(task);
    projects[id] = (
      id: id,
      label: task.project.isEmpty ? 'Без проекта' : task.project,
      count: (projects[id]?.count ?? 0) + 1,
    );
  }
  return HubMemberStats(
    total: active.length,
    late: count((task) => hubLate(task, now)),
    review: count(hubInReview),
    waiting: count((task) => _waiting.contains(hubColumnOf(task))),
    dueWeek: count((task) => _dueThisWeek(task, now)),
    withReviewer: count((task) => task.reviewers.isNotEmpty),
    important: count(
      (task) => task.important || task.priority == HubPriority.high,
    ),
    byStatus: [
      for (final group in hubByColumn(active, columns, now))
        (id: group.id, label: group.label, count: group.tasks.length),
    ],
    byPriority: [
      for (final priority in HubPriority.values)
        (
          id: priority.name,
          label: priority.label,
          count: count((task) => task.priority == priority),
        ),
    ],
    byProject: projects.values.toList()
      ..sort((a, b) {
        final order = b.count - a.count;
        return order == 0 ? a.label.compareTo(b.label) : order;
      }),
  );
}
