import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/time_tracking/domain/timesheet_description.dart';

void main() {
  test('notes need five characters besides outer spaces', () {
    expect(TimesheetDescription.notesAreValid(''), isFalse);
    expect(TimesheetDescription.notesAreValid('     '), isFalse);
    expect(TimesheetDescription.notesAreValid(' абвг '), isFalse);
    expect(TimesheetDescription.notesAreValid('абвгд'), isTrue);
  });

  test('a description that starts with a line break has only notes', () {
    final parsed = TimesheetDescription.parse('\nВстреча с клиентом');
    expect(parsed.task, '');
    expect(parsed.notes, 'Встреча с клиентом');
  });
}
