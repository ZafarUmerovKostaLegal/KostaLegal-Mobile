import '../../../core/router/app_routes.dart';
import '../domain/app_notification.dart';
import '../domain/notifications_logic.dart';

String? notificationTarget(AppNotification item) {
  final type = item.type.trim().toLowerCase();
  if (type.startsWith('ticket')) {
    final uuid = notificationTicket(item);
    return uuid == null ? AppRoutes.tickets : AppRoutes.ticketDetailPath(uuid);
  }
  if (type == 'expense_payment_confirmation') {
    final id = notificationExpense(item);
    return id == null
        ? AppRoutes.expensesPayouts
        : AppRoutes.expenseDetailPath(id);
  }
  if (type.startsWith('expense')) return AppRoutes.expenses;
  if (type == 'todo_board_invited') return AppRoutes.todoInvites;
  if (type.startsWith('todo_')) return AppRoutes.todo;
  if (type.startsWith('vacation') || type.startsWith('leave_request')) {
    return AppRoutes.vacationTab('inbox');
  }
  if (type == 'correspondence_review') {
    return AppRoutes.correspondenceAttention(outgoing: true);
  }
  if (type == 'correspondence_incoming') {
    return AppRoutes.correspondenceAttention();
  }
  if (type == 'correspondence_registered' ||
      type == 'correspondence_rejected') {
    return '${AppRoutes.correspondence}?direction=outgoing';
  }
  if (type.startsWith('correspondence')) return AppRoutes.correspondence;
  if (type.startsWith('legal_hub')) return AppRoutes.legalHub;
  if (type == 'invoice_issued') return AppRoutes.accountingInvoices;
  if (type.contains('for_review') || type.contains('partner_confirm')) {
    return AppRoutes.timeTrackingReviews;
  }
  return null;
}
