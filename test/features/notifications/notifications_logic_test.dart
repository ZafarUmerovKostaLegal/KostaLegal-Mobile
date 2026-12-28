import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/core/router/app_routes.dart';
import 'package:kosta_legal/features/notifications/domain/app_notification.dart';
import 'package:kosta_legal/features/notifications/domain/notifications_logic.dart';
import 'package:kosta_legal/features/notifications/presentation/notification_target.dart';

import 'notifications_test_support.dart';

AppNotification item(String type, [String text = '']) =>
    AppNotification(uuid: 'x', title: 'T', description: text, type: type);

void main() {
  test('only the roles the server lets write can publish', () {
    for (final role in [
      'Партнер',
      'IT отдел',
      'Офис менеджер',
      'Главный администратор',
    ]) {
      expect(canPublishNotifications(role), isTrue, reason: role);
    }
    for (final role in ['Сотрудник', 'Администратор', 'Бухгалтер', null]) {
      expect(canPublishNotifications(role), isFalse, reason: '$role');
    }
    expect(canPublishNotifications('Сотрудник', 'Партнер'), isTrue);
  });

  test('each type leads to its section', () {
    expect(
      notificationTarget(personalTicket),
      '/ticket/11111111-2222-3333-4444-555555555555',
    );
    expect(notificationTarget(item('ticket_approval')), AppRoutes.tickets);
    expect(notificationTarget(item('legal_hub_review')), AppRoutes.legalHub);
    expect(
      notificationTarget(
        item('expense_payment_confirmation', 'Подтвердите заявку EXP-12.'),
      ),
      '/expenses/EXP-12',
    );
    expect(
      notificationTarget(item('expense_payment_confirmation', 'Подтвердите')),
      AppRoutes.expensesPayouts,
    );
    expect(
      notificationTarget(item('todo_board_invited')),
      AppRoutes.todoInvites,
    );
    expect(notificationTarget(item('todo_card_assigned')), AppRoutes.todo);
    expect(
      notificationTarget(item('vacation_new')),
      AppRoutes.vacationTab('inbox'),
    );
    expect(
      notificationTarget(item('invoice_issued')),
      AppRoutes.accountingInvoices,
    );
    expect(notificationTarget(item('general')), isNull);
    expect(
      notificationTarget(item('correspondence_review')),
      AppRoutes.correspondenceAttention(outgoing: true),
    );
    expect(
      notificationTarget(item('correspondence_incoming')),
      AppRoutes.correspondenceAttention(),
    );
    expect(
      notificationTarget(item('correspondence_rejected')),
      '/correspondence?direction=outgoing',
    );
    expect(
      notificationTarget(item('report_for_review')),
      AppRoutes.timeTrackingReviews,
    );
  });

  test('the ticket mark is hidden from the text', () {
    expect(notificationText(personalTicket), 'Принтер');
  });

  test('archived and repeated items are dropped, newest go first', () {
    final sorted = sortedNotifications([
      announcement,
      personalTicket,
      personalTicket,
      const AppNotification(uuid: 'old', title: 'Старое', archived: true),
      const AppNotification(uuid: 'undated', title: 'Без даты'),
    ]);
    expect(sorted.map((row) => row.uuid), ['b', 'a', 'undated']);
  });

  test('search looks at the title and the text', () {
    final all = [announcement, personalTicket];
    expect(matchingNotifications(all, ' СОБРАНИЕ '), [announcement]);
    expect(matchingNotifications(all, 'принтер'), [personalTicket]);
    expect(matchingNotifications(all, ''), all);
    expect(matchingNotifications(all, 'нет такого'), isEmpty);
  });

  test('a notification needs a title and a text', () {
    expect(notificationProblem(title: ' ', description: 'x'), isNotNull);
    expect(notificationProblem(title: 'x', description: ' '), isNotNull);
    expect(notificationProblem(title: 'x', description: 'y'), isNull);
  });
}
