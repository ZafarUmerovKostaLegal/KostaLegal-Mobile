import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_logic.dart';
import 'package:kosta_legal/features/legal_hub/domain/hub_models.dart';

import 'hub_test_support.dart';

void main() {
  final now = DateTime(2026, 3, 10, 23, 30);
  DateTime day(int value) => DateTime(2026, 3, value);

  test('dates and hours are readable', () {
    expect(hubYmd(DateTime(2026, 3, 5)), '2026-03-05');
    expect(hubDate(null), '—');
    expect(hubMoment(DateTime(2026, 3, 5, 9, 7)), '05.03.2026 09:07');
    expect(hubHours(8), '8');
    expect(hubHours(10), '10');
    expect(hubHours(1.5), '1.5');
    expect(hubHours(0.25), '0.25');
    expect(hubDueText(day(9), now), 'просрочено 1 д');
    expect(hubDueText(day(10), now), 'сегодня');
    expect(hubDueText(day(12), now), 'ещё 2 д');
  });

  test('a column follows the board, then the status', () {
    expect(hubColumnOf(hubTask('a', column: 'hold')), 'hold');
    HubTask only(String status) => HubTask(id: 'a', title: 'a', status: status);
    expect(hubColumnOf(only('in_progress')), 'progress');
    expect(hubColumnOf(only('waiting_external')), 'waitGov');
    expect(hubColumnOf(only('pending_review')), 'associate');
    expect(hubColumnOf(only('?')), 'todo');
    expect(hubStatusOf('waitClient'), 'wait');
    expect(hubStatusOf('custom-1'), isNull);
    expect(hubColumnLabel('hold', hubColumns), 'На паузе');
    expect(hubColumnLabel('x', hubColumns), 'Своя колонка');
  });

  test('lateness ignores finished tasks', () {
    expect(hubLate(hubTask('a', due: day(9)), now), isTrue);
    expect(hubLate(hubTask('a', due: day(10)), now), isFalse);
    expect(hubLate(hubTask('a', column: 'done', due: day(1)), now), isFalse);
  });

  test('the review queue holds tasks waiting for the reviewer', () {
    final tasks = [
      hubTask('a', column: 'associate'),
      hubTask(
        'b',
        column: 'partner',
        reviewers: const [HubReviewer(8, approved: true), HubReviewer(9)],
      ),
      hubTask('c', column: 'progress'),
      hubTask('d', column: 'associate', archived: true),
    ];
    expect(hubQueue(tasks, 8).map((task) => task.id), ['a', 'b']);
    expect(hubAwaitingMe(tasks, 8), 1);
    expect(hubAwaitingMe(tasks, 9), 1);
    expect(hubQueue(tasks, null), isEmpty);
  });

  test('filters and search', () {
    final tasks = [
      hubTask('late', due: day(1)),
      hubTask('hot', priority: HubPriority.high),
      hubTask('old', archived: true),
    ];
    List<String> ids(HubFocus focus, [String search = '']) => [
      for (final task in hubVisible(
        tasks,
        now: now,
        focus: focus,
        search: search,
      ))
        task.id,
    ];
    expect(ids(HubFocus.all), ['late', 'hot']);
    expect(ids(HubFocus.late), ['late']);
    expect(ids(HubFocus.urgent), ['hot']);
    expect(ids(HubFocus.archive), ['old']);
    expect(ids(HubFocus.all, ' СВЕТЛОВА  hot'), ['hot']);

    expect(ids(HubFocus.all, 'cdtnkjdf'), ['late', 'hot']);
    expect(ids(HubFocus.all, 'нет'), isEmpty);
  });

  test('groups keep the board order and put urgent work first', () {
    final groups = hubByColumn(
      [
        hubTask('n', due: day(20)),
        hubTask('x', column: 'custom-1'),
        hubTask('h', priority: HubPriority.high),
        hubTask('l', due: day(2)),
        hubTask('p', column: 'progress'),
      ],
      hubColumns,
      now,
    );
    expect(groups.map((group) => group.id), ['todo', 'progress', 'custom-1']);
    expect(groups.first.tasks.map((task) => task.id), ['l', 'h', 'n']);

    final due = hubByDue([
      hubTask('none'),
      hubTask('later', due: day(30)),
      hubTask('week', due: day(17)),
      hubTask('tomorrow', due: day(11)),
      hubTask('today', due: day(10)),
      hubTask('late', due: day(9)),
    ], now);
    expect(due.map((group) => group.tasks.single.id), [
      'late',
      'today',
      'tomorrow',
      'week',
      'later',
      'none',
    ]);
  });

  test('review and finished columns are reached only by actions', () {
    final moves = hubMoves(hubTask('a'), hubColumns);
    expect(moves.map((column) => column.id), [
      'progress',
      'waitClient',
      'waitGov',
      'hold',
      'changes',
    ]);
    expect(hubMoves(hubTask('a', column: 'done'), hubColumns), isEmpty);
  });

  test('a project is found by id, else by its name', () {
    expect(hubProjectKey(hubTask('a')), 'p1');
    expect(hubProjectKey(hubTask('a', projectId: '')), 'сделка альфа');
    expect(hubProjectKey(const HubTask(id: 'a', title: 'a')), '—');
  });

  test('a reminder goes to whoever holds the task', () {
    expect(hubReminder(hubTask('a'), 7), isNull);
    expect(hubReminder(hubTask('a'), 8), (reviewer: false, count: 1));
    expect(hubReminder(hubTask('a', column: 'associate'), 7), (
      reviewer: true,
      count: 1,
    ));
    expect(hubReminder(hubTask('a', archived: true), 8), isNull);
  });

  test('the main action depends on what is allowed', () {
    expect(hubMainAction(const {}), isNull);
    expect(
      hubMainAction(const {HubAction.reassign, HubAction.take}),
      HubAction.take,
    );
    const review = {HubAction.approve, HubAction.returned};
    expect(hubMainAction(review), HubAction.approve);
    expect(hubActionLabel(HubAction.approve, review), 'Утвердить');
    const early = {HubAction.approve, HubAction.submit};
    expect(hubMainAction(early), HubAction.submit);
    expect(hubActionLabel(HubAction.approve, early), 'Утвердить сразу');
    for (final action in HubAction.values) {
      expect(hubActionHint(action, hubTask('a'), early), isNotEmpty);
    }
    expect(hubLeaving(hubTask('a', assignees: const [boris, me]), 7), 7);
    expect(hubLeaving(hubTask('a', assignees: const [boris]), 7), 8);
  });

  test('teammates are unique and sorted', () {
    final mates = hubMates(const [
      HubTeam(id: '1', name: 'A', members: [vera, boris]),
      HubTeam(
        id: '2',
        name: 'B',
        members: [boris],
        grants: [HubGrant(id: 'g', person: guest)],
      ),
    ]);
    expect(mates, [boris, vera, guest]);
    expect(hubPersonName(8, mates), 'Борис Лесной');
    expect(hubPersonName(99, mates), 'Сотрудник №99');
  });

  test('the day is open to associates and above', () {
    expect(canSeeHubDay(hubUser('Partner')), isTrue);
    expect(canSeeHubDay(hubUser('Senior Associate')), isTrue);
    expect(canSeeHubDay(hubUser('Associate')), isTrue);
    expect(canSeeHubDay(hubUser('Junior Associate')), isFalse);
    expect(canSeeHubDay(hubUser('Trainee')), isFalse);
    expect(canSeeHubDay(hubUser('IT специалист')), isFalse);
    expect(canSeeHubDay(null), isFalse);
  });

  test('a draft needs its required fields', () {
    const matter = HubMatter(id: 'p', name: 'П');
    String? problem({
      String title = 'Т',
      HubMatter? to = matter,
      List<HubPerson> who = const [me],
      DateTime? due,
    }) => hubDraftProblem(
      HubDraft(title: title, matter: to, assignees: who, dueOn: due),
    );
    expect(problem(title: ' '), 'Укажите название');
    expect(problem(to: null), 'Выберите проект');
    expect(problem(who: const []), 'Выберите ответственного');
    expect(problem(), 'Укажите срок клиента');
    expect(problem(due: now), isNull);
  });

  test('archives may be larger than other files', () {
    const size = 20 * 1024 * 1024;
    expect(
      hubFileProblem((path: '', name: 'a.pdf', size: size)),
      'Файл «a.pdf» больше 15 МБ',
    );
    expect(hubFileProblem((path: '', name: 'a.ZIP', size: size)), isNull);
    expect(
      hubFileProblem((path: '', name: 'a.pdf', size: 0)),
      'Файл «a.pdf» пустой',
    );
  });

  test('the day starts with those who logged most', () {
    final sorted = sortHubDay(const [
      HubDayPerson(id: 1, name: 'Б'),
      HubDayPerson(id: 2, name: 'А'),
      HubDayPerson(
        id: 3,
        events: [HubEvent(id: 'e', kind: 'created')],
      ),
      HubDayPerson(id: 4, entries: [HubTimeEntry(id: 't', hours: 2)]),
    ]);
    expect(sorted.map((person) => person.id), [4, 3, 2, 1]);
    expect(hubEventLabel('returned'), 'Возвращена на доработку');
    expect(hubEventLabel('?'), 'Действие с задачей');
    expect(hubEventHasText('returned'), isTrue);
  });
}
