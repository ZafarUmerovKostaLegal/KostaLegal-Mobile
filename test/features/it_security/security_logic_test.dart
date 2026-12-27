import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/it_security/domain/security_logic.dart';
import 'package:kosta_legal/features/it_security/domain/security_models.dart';

import 'security_test_support.dart';

void main() {
  List<String> ids(GuardFilter filter) => [
    for (final row in guardEvents(journal, filter)) row.id,
  ];

  test('users come from events and keep a short login', () {
    expect(guardUsers(journal), [ivan, petr]);
    expect((ivan.login, ivan.fullName), ('ivan', r'PC-1\ivan'));
    expect(const GuardUser(host: '', account: 'x').fullName, 'x');
  });

  test('filters combine', () {
    expect(ids(const GuardFilter()), ['e1', 'e2', 'e3', 'e4', 'e5']);
    expect(ids(const GuardFilter(status: GuardStatus.blocked)), [
      'e1',
      'e4',
      'e5',
    ]);
    expect(ids(GuardFilter(userId: petr.id)), ['e3']);
    expect(ids(const GuardFilter(channel: GuardChannel.fs)), ['e2']);
    expect(ids(const GuardFilter(query: ' MAIL.')), ['e3']);
    expect(ids(const GuardFilter(query: r'pc-2\petr')), ['e3']);
    expect(
      GuardFilter(userId: ivan.id, channel: GuardChannel.fs, query: 'a').count,
      2,
    );
  });

  test('counts for chips ignore the chosen status', () {
    final counts = statusCounts(
      journal,
      GuardFilter(status: GuardStatus.blocked, userId: ivan.id),
    );
    expect(counts, {
      null: 4,
      GuardStatus.blocked: 3,
      GuardStatus.allowed: 0,
      GuardStatus.logged: 1,
    });
  });

  test('stats leave the clipboard out of files', () {
    expect(guardStats(journal), (events: 5, blocked: 3, actions: 1, files: 2));
  });

  test('newest first, unknown time last, equal times keep their order', () {
    final at = DateTime(2026);
    final undated = GuardEvent(
      id: 'x',
      user: ivan,
      kind: GuardKind.send,
      status: GuardStatus.blocked,
      channel: GuardChannel.fs,
      name: 'x',
    );
    final sorted = newestFirst([
      undated,
      event('a', at: at),
      event('b', at: at),
      event('c', at: DateTime(2027)),
    ]);
    expect([for (final row in sorted) row.id], ['c', 'a', 'b', 'x']);
  });

  test('days and labels', () {
    final days = guardDays(journal);
    expect(
      [for (final day in days) (day.events.length, day.blocked)],
      [(2, 1), (1, 0), (2, 2)],
    );
    expect(dayLabel(days[0].day, today), 'Сегодня, 26 октября');
    expect(dayLabel(days[1].day, today), 'Вчера, 25 октября');
    expect(dayLabel(days[2].day, today), '1 сентября');
    expect(dayLabel(DateTime(2025, 1, 2), today), '2 января 2025');
    expect(dayLabel(null, today), 'Без даты');
    expect(monthLabel(DateTime(2026, 5)), 'Май 2026');
  });

  test('files are summed per user', () {
    final files = guardFiles(journal);
    expect(files.length, 2);
    expect(files.first.last.id, 'e1');
    expect(
      (files.first.blocked, files.first.edits, files.first.total),
      (2, 1, 3),
    );
  });

  test('history holds one file, a clipboard event stands alone', () {
    final history = guardHistory(journal, journal.first);
    expect([for (final row in history.events) row.id], ['e1', 'e2', 'e4']);
    expect(history.targets, [
      (label: 'Telegram', count: 1),
      (label: 'Почта', count: 1),
    ]);
    expect(guardHistory(journal, journal.last).events, [journal.last]);
  });

  test('people are ranked by blocks and searched by login or host', () {
    final people = guardPeople(journal, const GuardFilter());
    expect([for (final person in people) person.user], [ivan, petr]);
    expect((people.first.events, people.first.blocked), (4, 3));
    expect(
      guardPeople(journal, const GuardFilter(query: 'pc-2')).single.user,
      petr,
    );
    final quiet = guardPeople(
      journal,
      const GuardFilter(status: GuardStatus.allowed),
    );
    expect(quiet.last.last, isNull);
  });

  test('user report counts only blocked sends', () {
    final report = guardUserReport(journal, ivan, const GuardFilter());
    expect(report.days, [
      (label: '26.10', count: 1),
      (label: '01.09', count: 1),
    ]);
    expect(report.files, [(label: 'договор.txt', count: 2)]);
  });

  test('event texts', () {
    expect(eventTitle(journal[0]), 'Отправка заблокирована');
    expect(eventTitle(journal[2]), 'Отправка разрешена');
    expect(eventDetail(journal[0]), 'куда: Telegram');
    expect(eventDetail(journal[1]), r'C:\Work');
    expect(eventDetail(event('n', note: 'Больше лимита')), 'Больше лимита');
    expect(eventDetail(event('n', target: '')), 'Получатель не определён');
  });

  test('limits: shared and personal', () {
    const limits = [
      GuardLimit(megabytes: 100),
      GuardLimit(host: 'PC-1', account: r'KL\ivan', megabytes: 0),
    ];
    expect(sharedLimit(limits), 100);
    expect(userLimit(limits, ivan), 0);
    expect(userLimit(limits, petr), isNull);
    expect(sharedLimit(const []), isNull);
    expect(GuardLimit.of(null, 5), const GuardLimit(megabytes: 5));
  });

  test('limit input', () {
    expect(parseLimit(' '), (megabytes: null, error: null));
    expect(parseLimit('0').megabytes, 0);
    expect(parseLimit('100000').megabytes, 100000);
    for (final bad in ['-1', '100001', '1.5', 'много']) {
      expect(parseLimit(bad).error, isNotNull, reason: bad);
    }
  });

  test('stored files: any owner matches, months go down', () {
    List<String> found(GuardFilter filter) => [
      for (final file in storedFiles(storedCopies, filter)) file.name,
    ];
    expect(found(GuardFilter(userId: petr.id)), ['договор.txt', 'старый.pdf']);
    expect(found(GuardFilter(userId: ivan.id)), ['договор.txt']);
    expect(found(const GuardFilter(query: 'СТАРЫЙ')), ['старый.pdf']);
    final months = storedMonths(storedCopies.reversed.toList());
    expect(months.first.month, DateTime(2026, 10));
    expect(storedBytes(storedCopies), 3072);
  });

  test('file names cannot leave their folder', () {
    expect(safeName(r'..\..\a.txt'), 'a.txt');
    expect(safeName('../../etc/passwd'), isNot(contains('/')));
    expect(safeName('???'), 'file');
    expect(safeName('${'д' * 300}.pdf').length, 120);
    expect(safeName('${'д' * 300}.pdf'), endsWith('.pdf'));
    expect(safeName('Договор аренды.pdf'), 'Договор аренды.pdf');
  });

  test('report for one user and for everyone', () {
    final one = securityReport(journal, GuardFilter(userId: ivan.id), today);
    final text = [
      for (final block in one.blocks) ...[block.heading, ...block.lines],
    ].join('\n');
    expect(one.fileName, 'Отчет_ivan_26.10.2026.pdf');
    expect(text, contains(r'Пользователь: PC-1\ivan'));
    expect(text, contains('Период: 01.09.2026 – 26.10.2026'));
    expect(text, contains('Telegram — 1'));
    expect(text, isNot(contains('отчёт.pdf')));

    final all = securityReport(journal, const GuardFilter(), today);
    expect(all.blocks.length, 3);
    expect(all.blocks.last.lines.length, 5);
    final empty = securityReport(const [], const GuardFilter(), today);
    expect(empty.blocks.last.lines, ['Нет записей']);
  });
}
