import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/auth/domain/entities/user.dart';
import 'package:kosta_legal/features/call_schedule/domain/call_logic.dart';
import 'package:kosta_legal/features/call_schedule/domain/call_models.dart';

import 'call_test_support.dart';

void main() {
  test('the firm calendar goes first, then the main one', () {
    final options = calendarOptions(const [
      CallCalendar(id: 'z', name: 'Zoom'),
      CallCalendar(id: 'k', name: 'Kosta-Legal calls'),
      CallCalendar(id: 'a', name: 'архив'),
    ]);
    expect(options.map((row) => row.id), ['k', 'default', 'z', 'a']);
    expect(options.first.name, 'Kosta Legal');
    expect(calendarOptions(const []).single.id, defaultCalendarId);
  });

  test('labels are readable', () {
    expect([1, 3, 5, 11, 21, 112].map(callCountLabel), [
      '1 событие',
      '3 события',
      '5 событий',
      '11 событий',
      '21 событие',
      '112 событий',
    ]);
    expect([0, 45, 60, 90].map(callDuration), [
      '',
      '45 мин',
      '1 ч',
      '1 ч 30 мин',
    ]);
    expect([10, 2048, 20480, 5 * 1024 * 1024].map(callFileSize), [
      '10 Б',
      '2.0 КБ',
      '20 КБ',
      '5.0 МБ',
    ]);
    expect(callTime(standup), '10:00');
    expect(
      callTime(CallEvent(id: 'x', title: '', start: callToday, allDay: true)),
      'Весь день',
    );
  });

  test('join links are named and only https ones are opened', () {
    expect(callLinkLabel(standup.links.first), 'Открыть в Zoom');
    expect(
      callLinkLabel(const CallLink('https://outlook.office.com/x', 'other')),
      'Открыть в Outlook',
    );
    expect(
      callLinkLabel(const CallLink('https://a.test', 'other')),
      'Открыть ссылку на встречу',
    );
    expect(
      safeCallUri(' https://zoom.us/j/1 '),
      Uri.parse('https://zoom.us/j/1'),
    );
    for (final url in [
      'http://zoom.us/j/1',
      'https://user:pass@zoom.us',
      'javascript:alert(1)',
      '',
    ]) {
      expect(safeCallUri(url), isNull, reason: url);
    }
  });

  test('calls are grouped by day in time order', () {
    final early = CallEvent(
      id: 'e0',
      title: 'Рано',
      start: DateTime(2026, 5, 14, 8),
    );
    final days = callsByDay([standup, later, early]);
    expect(days['2026-05-14'], [early, standup]);
    expect(days['2026-05-20'], [later]);
  });

  test('a draft needs a subject and a positive length', () {
    final from = DateTime(2026, 5, 14, 10);
    final to = DateTime(2026, 5, 14, 11);
    expect(
      callDraftProblem(CallDraft(subject: ' ', start: from, end: to)),
      'Укажите тему',
    );
    expect(
      callDraftProblem(CallDraft(subject: 'x', start: to, end: to)),
      isNotNull,
    );
    expect(
      callDraftProblem(CallDraft(subject: 'x', start: from, end: to)),
      isNull,
    );
  });

  test('a file is deleted by its author or an administrator', () {
    const file = CallDayFile(id: 'f', name: 'f', uploadedBy: 7);
    User user(int id, String role) =>
        User(id: id, email: '', displayName: '', role: role);
    expect(canDeleteCallFile(file, user(7, 'Сотрудник')), isTrue);
    expect(canDeleteCallFile(file, user(8, 'Сотрудник')), isFalse);
    expect(canDeleteCallFile(file, user(8, 'Партнер')), isFalse);
    expect(canDeleteCallFile(file, user(8, 'Администратор')), isTrue);
    expect(canDeleteCallFile(file, null), isFalse);
  });
}
