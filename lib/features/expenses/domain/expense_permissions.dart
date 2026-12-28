import 'package:equatable/equatable.dart';

import '../../../core/auth/org_roles.dart';
import 'entities/expense.dart';
import 'entities/expense_sections.dart';

class ExpenseViewer extends Equatable {
  const ExpenseViewer({
    required this.id,
    this.email,
    this.displayName,
    this.role,
    this.position,
  });

  final int id;
  final String? email;
  final String? displayName;
  final String? role;
  final String? position;

  bool get canModerate => ExpenseAccess.canModerate(role, position);

  bool get isViewOnly => ExpenseAccess.isViewOnlyManager(role, position);

  bool get isPaymentConfirmer =>
      isExpensePaymentConfirmer(email, displayName: displayName);

  @override
  List<Object?> get props => [id, email, displayName, role, position];
}

const expensePaymentConfirmerEmails = [
  'aakhmadjonov@kostalegal.com',
  'tester@kostalegal.com',
];

bool _looksLikeConfirmer(String? value) {
  final raw = (value ?? '').trim().toLowerCase();
  if (raw.isEmpty) return false;
  if (expensePaymentConfirmerEmails.contains(raw)) return true;
  final local = raw.contains('@') ? raw.split('@').first : raw;
  if (expensePaymentConfirmerEmails.any((e) => e.split('@').first == local)) {
    return true;
  }
  return raw.contains('aakhmadjonov') || raw.contains('akhmadjonov');
}

bool isExpensePaymentConfirmer(String? email, {String? displayName}) =>
    _looksLikeConfirmer(email) || _looksLikeConfirmer(displayName);

bool isEmployeePersonalFundsPayout(Expense e) {
  if (e.expenseType == 'partner_expense') return false;
  return (e.paymentMethod ?? '').trim().toLowerCase() == 'cash';
}

bool isExpenseAuthor(Expense e, ExpenseViewer viewer) =>
    e.createdByUserId != 0 && e.createdByUserId == viewer.id;

bool isModerationBlockedForOwnExpense(Expense e, ExpenseViewer viewer) =>
    viewer.canModerate && isExpenseAuthor(e, viewer);

String expenseStatusText(Expense e) {
  final own = isEmployeePersonalFundsPayout(e);
  return switch (e.status) {
    ExpenseStatus.approved when own => 'Ожидает компенсацию',
    ExpenseStatus.approved when e.expenseType != 'partner_expense' =>
      'Ожидает оплаты',
    ExpenseStatus.paid when own => 'Возмещено',
    _ => e.statusLabel,
  };
}

String expenseActionText(Expense e, ExpenseAction action) =>
    action == ExpenseAction.pay && isEmployeePersonalFundsPayout(e)
    ? 'Возместить'
    : action.label;

bool canConfirmExpensePayout(Expense e, ExpenseViewer viewer) {
  if (isEmployeePersonalFundsPayout(e)) {
    return viewer.isPaymentConfirmer || viewer.canModerate;
  }
  return viewer.canModerate;
}

const _withdrawForbidden = {
  ExpenseStatus.paid,
  ExpenseStatus.closed,
  ExpenseStatus.rejected,
  ExpenseStatus.withdrawn,
};

List<ExpenseAction> allowedExpenseActions(Expense e, ExpenseViewer viewer) {
  final author = isExpenseAuthor(e, viewer);
  final blockedForOwn = isModerationBlockedForOwnExpense(e, viewer);
  return [
    if (author &&
        (e.status == ExpenseStatus.draft ||
            e.status == ExpenseStatus.revisionRequired))
      ExpenseAction.submit,
    if (e.status == ExpenseStatus.pendingApproval &&
        viewer.canModerate &&
        !blockedForOwn) ...[
      ExpenseAction.approve,
      ExpenseAction.reject,
      ExpenseAction.revise,
    ],
    if (e.status == ExpenseStatus.approved &&
        !blockedForOwn &&
        canConfirmExpensePayout(e, viewer))
      ExpenseAction.pay,
    if (e.status == ExpenseStatus.paid &&
        !blockedForOwn &&
        canConfirmExpensePayout(e, viewer))
      ExpenseAction.unpay,
    if (e.status == ExpenseStatus.approved &&
        !blockedForOwn &&
        viewer.canModerate)
      ExpenseAction.unapprove,
    if (author && !viewer.isViewOnly && !_withdrawForbidden.contains(e.status))
      ExpenseAction.withdraw,
  ];
}

bool canEditExpense(Expense e, ExpenseViewer viewer) =>
    (e.status == ExpenseStatus.draft ||
        e.status == ExpenseStatus.revisionRequired) &&
    (viewer.canModerate || isExpenseAuthor(e, viewer));

const _authorDeletable = {
  ExpenseStatus.draft,
  ExpenseStatus.revisionRequired,
  ExpenseStatus.pendingApproval,
  ExpenseStatus.withdrawn,
  ExpenseStatus.rejected,
};

bool canDeleteExpense(Expense e, ExpenseViewer viewer) {
  if (canAccessAdminOnlyModules(viewer.role)) return true;
  if (viewer.canModerate) {
    return e.status != ExpenseStatus.paid && e.status != ExpenseStatus.closed;
  }
  if (!isExpenseAuthor(e, viewer)) return false;
  if (viewer.isViewOnly) return e.status == ExpenseStatus.draft;
  return _authorDeletable.contains(e.status);
}

bool showOwnPendingModerationHint(Expense e, ExpenseViewer viewer) {
  if (e.expenseType == 'partner_expense') return false;
  return e.status == ExpenseStatus.pendingApproval &&
      isModerationBlockedForOwnExpense(e, viewer);
}

const _receiptUploadStatuses = {
  ExpenseStatus.pendingApproval,
  ExpenseStatus.approved,
  ExpenseStatus.paid,
  ExpenseStatus.notReimbursable,
};

const _editableStatuses = {ExpenseStatus.draft, ExpenseStatus.revisionRequired};

const _documentStatuses = {
  ..._editableStatuses,
  ExpenseStatus.pendingApproval,
  ExpenseStatus.approved,
  ExpenseStatus.paid,
};

bool canUploadExpenseReceipt(Expense e, ExpenseViewer viewer) =>
    _receiptUploadStatuses.contains(e.status) &&
    (viewer.canModerate || isExpenseAuthor(e, viewer));

bool canDeleteExpenseFile(
  Expense e,
  ExpenseAttachment file,
  ExpenseViewer viewer,
) {
  if (canAccessAdminOnlyModules(viewer.role)) return true;
  final document = file.kind == ExpenseFileKind.document;
  if (isExpenseAuthor(e, viewer)) {
    return document
        ? _documentStatuses.contains(e.status)
        : _editableStatuses.contains(e.status) ||
              _receiptUploadStatuses.contains(e.status);
  }
  return viewer.canModerate &&
      file.kind == ExpenseFileKind.receipt &&
      _receiptUploadStatuses.contains(e.status);
}
