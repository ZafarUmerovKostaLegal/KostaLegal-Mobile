import 'package:flutter/material.dart';

import '../domain/entities/expense.dart';
import '../domain/entities/expense_sections.dart';

Color expenseStatusColor(ExpenseStatus status) {
  switch (status) {
    case ExpenseStatus.draft:
      return const Color(0xFF64748B);
    case ExpenseStatus.pendingApproval:
      return const Color(0xFFF59E0B);
    case ExpenseStatus.revisionRequired:
      return const Color(0xFFEA580C);
    case ExpenseStatus.approved:
      return const Color(0xFF2563EB);
    case ExpenseStatus.rejected:
      return const Color(0xFFEF4444);
    case ExpenseStatus.paid:
      return const Color(0xFF16A34A);
    case ExpenseStatus.closed:
      return const Color(0xFF0F766E);
    case ExpenseStatus.notReimbursable:
      return const Color(0xFF64748B);
    case ExpenseStatus.withdrawn:
      return const Color(0xFF94A3B8);
    case ExpenseStatus.unknown:
      return const Color(0xFF64748B);
  }
}

IconData expenseStatusIcon(ExpenseStatus status) {
  switch (status) {
    case ExpenseStatus.draft:
      return Icons.edit_outlined;
    case ExpenseStatus.pendingApproval:
      return Icons.schedule_rounded;
    case ExpenseStatus.revisionRequired:
      return Icons.edit_note_rounded;
    case ExpenseStatus.approved:
      return Icons.verified_rounded;
    case ExpenseStatus.rejected:
      return Icons.cancel_rounded;
    case ExpenseStatus.paid:
      return Icons.check_circle_rounded;
    case ExpenseStatus.closed:
      return Icons.task_alt_rounded;
    case ExpenseStatus.notReimbursable:
      return Icons.block_rounded;
    case ExpenseStatus.withdrawn:
      return Icons.undo_rounded;
    case ExpenseStatus.unknown:
      return Icons.info_outline_rounded;
  }
}

String expenseSavedMessage(Expense expense) => switch (expense.status) {
  ExpenseStatus.draft => 'Черновик сохранён',
  ExpenseStatus.pendingApproval => 'Заявка отправлена на согласование',
  ExpenseStatus.approved => 'Расход записан',
  _ => 'Изменения сохранены',
};

String formatExpenseDate(DateTime? date) {
  if (date == null) return '—';
  return '${date.day.toString().padLeft(2, '0')}.'
      '${date.month.toString().padLeft(2, '0')}.'
      '${date.year}';
}

String formatMoney(double value, {String? currency}) {
  final whole = value.truncateToDouble() == value;
  final raw = (whole ? value.toStringAsFixed(0) : value.toStringAsFixed(2))
      .replaceFirst('-', '');
  final parts = raw.split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]} ',
  );
  final sign = value < 0 ? '−' : '';
  final body = parts.length == 1 ? intPart : '$intPart,${parts[1]}';
  return currency == null ? '$sign$body' : '$sign$body $currency';
}

IconData expenseSectionIcon(ExpenseSection section) {
  switch (section) {
    case ExpenseSection.company:
      return Icons.apartment_rounded;
    case ExpenseSection.corporateCard:
      return Icons.credit_card_rounded;
    case ExpenseSection.partners:
      return Icons.handshake_outlined;
    case ExpenseSection.clients:
      return Icons.work_outline_rounded;
    case ExpenseSection.approvals:
      return Icons.fact_check_outlined;
    case ExpenseSection.cash:
      return Icons.account_balance_wallet_outlined;
  }
}

IconData expensePaymentIcon(String? method) {
  switch ((method ?? '').trim().toLowerCase()) {
    case 'card':
      return Icons.credit_card_rounded;
    case 'transfer':
      return Icons.account_balance_outlined;
    default:
      return Icons.payments_outlined;
  }
}
