import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_layout.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_logic.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_member_stats.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_models.dart';

import 'hub_test_support.dart';

HubProject _project(String id) =>
    HubProject(id: id, name: 'Проект $id', stage: HubStage.todo);

void main() {
  const layout = HubLayout(
    folders: [
      HubFolder(id: 'f1', name: 'Суды', projectIds: ['b', 'gone', 'a']),
      HubFolder(id: 'f2', name: 'Сделки'),
    ],
    archived: {'d'},
  );

  test('projects follow the folder order, the rest stay loose', () {
    final groups = groupHubProjects([
      for (final id in ['a', 'b', 'c', 'd']) _project(id),
    ], layout);
    expect(groups.folders.first.projects.map((row) => row.id), ['b', 'a']);
    expect(groups.folders.last.projects, isEmpty);
    expect(groups.loose.single.id, 'c');
    expect(groups.archived.single.id, 'd');
    expect(
      groupHubProjects([_project('a')], layout, searching: true).folders,
      hasLength(1),
    );
  });

  test('a project lives in one folder at a time', () {
    final moved = layout.move('a', 'f2');
    expect(moved.folderOf('a')!.id, 'f2');
    expect(moved.folders.first.projectIds, ['b', 'gone']);
    expect(moved.move('a', null).folderOf('a'), isNull);
    expect(moved.archived, {'d'});
  });

  test('archiving, renaming and removing keep the other folders', () {
    expect(layout.archive('a', true).archived, {'a', 'd'});
    expect(layout.archive('d', false).archived, isEmpty);
    final renamed = layout.replace(
      layout.folders.first.copyWith(name: 'Споры', collapsed: true),
    );
    expect(renamed.folders.map((row) => row.name), ['Споры', 'Сделки']);
    expect(renamed.folders.first.projectIds, ['b', 'gone', 'a']);
    expect(layout.remove('f1').folders.single.id, 'f2');
  });

  test('new ids are accepted by the server and label keys are not', () {
    final allowed = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{0,39}$');
    expect(hubNewId('c', DateTime(2026)), matches(allowed));
    expect(canArrangeHubProject(_project('0f3a-12')), isTrue);
    expect(canArrangeHubProject(_project('сделка альфа')), isFalse);
    expect(isHubCustomColumn((id: 'c-1', label: 'Суд')), isTrue);
    expect(isHubCustomColumn(hubColumns.first), isFalse);
  });

  test('member statistics count only active tasks', () {
    final now = DateTime.now();
    final stats = hubMemberStats(
      [
        hubTask('late', due: hubDay(-1), priority: HubPriority.high),
        hubTask('week', due: hubDay(7), column: 'waitGov'),
        hubTask('later', due: hubDay(8), column: 'associate'),
        hubTask('none', reviewers: const [], projectId: 'p2', important: true),
        hubTask('done', column: 'done'),
        hubTask('hidden', archived: true),
      ],
      hubColumns,
      now,
    );
    expect(stats.total, 4);
    expect(stats.late, 1);
    expect(stats.dueWeek, 1);
    expect(stats.waiting, 1);
    expect(stats.review, 1);
    expect(stats.withReviewer, 3);
    expect(stats.important, 2);
    expect(
      {for (final row in stats.byStatus) row.id: row.count},
      {'todo': 2, 'waitGov': 1, 'associate': 1},
    );
    expect(stats.byPriority.map((row) => row.count), [1, 3, 0]);
    expect(stats.byProject.map((row) => row.count), [3, 1]);
  });

  test('archives are recognised by extension', () {
    expect(isHubArchive('Папка.ZIP'), isTrue);
    expect(isHubArchive('a.tgz'), isTrue);
    expect(isHubArchive('zip'), isFalse);
    expect(isHubArchive('a.pdf'), isFalse);
    expect(hubFileSize(900), '900 Б');
    expect(hubFileSize(2048), '2 КБ');
    expect(hubFileSize(1572864), '1,5 МБ');
  });
}
