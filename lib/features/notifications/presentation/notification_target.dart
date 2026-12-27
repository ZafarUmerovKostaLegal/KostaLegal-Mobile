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
    return id == null ? AppRoutes.expenses : AppRoutes.expenseDetailPath(id);
  }
  if (type.startsWith('expense')) return AppRoutes.expenses;
  if (type.startsWith('todo_')) return AppRoutes.todo;
  if (type.startsWith('vacation') || type.startsWith('leave_request')) {
    return AppRoutes.vacationSchedule;
  }
  if (type.startsWith('correspondence')) return AppRoutes.correspondence;
  if (type.startsWith('legal_hub')) return AppRoutes.legalHub;
  if (type == 'invoice_issued') return AppRoutes.accountingInvoices;
  if (type.contains('for_review') || type.contains('partner_confirm')) {
    return AppRoutes.timeTracking;
  }
  return null;
}
