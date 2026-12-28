import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_form.dart';
import '../../domain/expense_money.dart';
import '../../domain/expense_permissions.dart';
import '../../domain/expense_report.dart';
import '../expense_ui.dart';
import 'expense_detail_sections.dart';

class ExpenseDetailBody extends StatelessWidget {
  const ExpenseDetailBody({
    super.key,
    required this.expense,
    required this.viewer,
    required this.loading,
    required this.onRefresh,
    required this.onAction,
    required this.onEdit,
    required this.onDelete,
    required this.onAddReceipt,
    required this.onOpenFile,
    required this.onDeleteFile,
    required this.onCopyCard,
    this.projectLabel,
    this.error,
  });

  final Expense expense;
  final ExpenseViewer viewer;
  final bool loading;
  final Future<void> Function() onRefresh;
  final ValueChanged<ExpenseAction> onAction;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final String? error;

  final String? projectLabel;
  final VoidCallback onAddReceipt;
  final ValueChanged<ExpenseAttachment> onOpenFile;
  final ValueChanged<ExpenseAttachment> onDeleteFile;
  final ValueChanged<String> onCopyCard;

  String _signed(ExpensePerson person, DateTime? at) =>
      at == null ? person.name : '${person.name}\n${formatExpenseDate(at)}';

  bool _hasText(String? value) => value != null && value.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final author = _hasText(expense.authorName)
        ? expense.authorName!
        : viewer.id == expense.createdByUserId
        ? 'Вы'
        : 'Пользователь #${expense.createdByUserId}';
    final actions = allowedExpenseActions(expense, viewer);
    final editable = error == null && canEditExpense(expense, viewer);
    final deletable = canDeleteExpense(expense, viewer);
    final receiptAllowed = canUploadExpenseReceipt(expense, viewer);
    final ownPendingHint = showOwnPendingModerationHint(expense, viewer);
    final statusColor = expenseStatusColor(expense.status);
    final partner = expensePartnerLabel(expense);
    final project = projectLabel ?? expense.projectName;
    final card = cardDigits(expense.reimbursementCardNumber);
    final equivalent = expense.equivalentAmount ?? 0;
    final rate = equivalent > 0
        ? [
            formatMoney(equivalent, currency: 'USD'),
            if ((expense.exchangeRate ?? 0) > 1)
              'курс ${formatMoney(expense.exchangeRate!)}',
          ].join('\n')
        : null;
    final rows = <({IconData icon, String label, String value, Color? accent})>[
      (
        icon: Icons.payments_outlined,
        label: 'Сумма',
        value: expense.formattedAmount,
        accent: null,
      ),
      if (_hasText(rate))
        (
          icon: Icons.currency_exchange_rounded,
          label: 'Эквивалент',
          value: rate!,
          accent: null,
        ),
      (
        icon: expenseStatusIcon(expense.status),
        label: 'Статус',
        value: expenseStatusText(expense),
        accent: statusColor,
      ),
      (
        icon: Icons.person_outline_rounded,
        label: 'Автор',
        value: author,
        accent: null,
      ),
      (
        icon: Icons.calendar_today_rounded,
        label: 'Дата',
        value: formatExpenseDate(expense.date),
        accent: null,
      ),
      if (ExpenseCatalog.typeLabel(expense.expenseType) case final type?)
        (
          icon: Icons.category_outlined,
          label: 'Тип',
          value: type,
          accent: null,
        ),
      if (ExpenseCatalog.categoryLabel(expense.expenseSubtype) case final name?)
        (
          icon: Icons.label_outline_rounded,
          label: 'Категория',
          value: name,
          accent: null,
        ),
      if (partner.isNotEmpty)
        (
          icon: Icons.handshake_outlined,
          label: 'Партнёр',
          value: partner,
          accent: null,
        ),
      if (ExpenseCatalog.paymentLabel(expense.paymentMethod) case final name?)
        (
          icon: expensePaymentIcon(expense.paymentMethod),
          label: 'Оплата',
          value: name,
          accent: null,
        ),
      if (expense.expenseType != partnerExpenseType)
        (
          icon: Icons.swap_horiz_rounded,
          label: 'Клиент',
          value: expense.isReimbursable ? 'Возмещает' : 'Не возмещает',
          accent: null,
        ),
      if (_hasText(project))
        (
          icon: Icons.work_outline_rounded,
          label: 'Проект',
          value: project!,
          accent: null,
        ),
      if (_hasText(expense.vendor))
        (
          icon: Icons.storefront_outlined,
          label: 'Поставщик',
          value: expense.vendor!,
          accent: null,
        ),
      if (_hasText(expense.businessPurpose))
        (
          icon: Icons.flag_outlined,
          label: 'Цель',
          value: expense.businessPurpose!,
          accent: null,
        ),
      if (expense.approvedBy case final person?)
        (
          icon: Icons.verified_rounded,
          label: 'Одобрил(а)',
          value: _signed(person, expense.approvedAt),
          accent: null,
        ),
      if (expense.paidBy case final person?)
        (
          icon: Icons.check_circle_rounded,
          label: 'Оплату отметил(а)',
          value: _signed(person, expense.paidAt),
          accent: null,
        ),
      if (_hasText(expense.rejectionReason))
        (
          icon: Icons.error_outline_rounded,
          label: 'Причина',
          value: expense.rejectionReason!,
          accent: scheme.error,
        ),
    ];

    return RefreshIndicator.adaptive(
      onRefresh: onRefresh,
      child: ResponsivePageBody(
        edgeToEdge: true,
        child: Builder(
          builder: (context) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: PageInsets.list(context),
            children: [
              Text(
                expense.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 14),
              _SummaryCard(expense: expense),
              if (error case final message?) ...[
                const SizedBox(height: 12),
                Text(message, style: TextStyle(color: scheme.error)),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: loading ? null : onRefresh,
                    child: const Text('Повторить'),
                  ),
                ),
              ],
              if (loading) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(minHeight: 2),
              ],
              if (ownPendingHint) ...[
                const SizedBox(height: 12),
                Text(
                  'Это ваша заявка — согласовать её может другой модератор.',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
              if (actions.isNotEmpty || editable || deletable) ...[
                const SizedBox(height: 16),
                ExpensePanel(
                  title: 'Действия',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final action in actions)
                        _ActionButton(
                          action: action,
                          label: expenseActionText(expense, action),
                          onPressed: loading ? null : () => onAction(action),
                        ),
                      if (editable)
                        OutlinedButton(
                          onPressed: loading ? null : onEdit,
                          child: const Text('Изменить'),
                        ),
                      if (deletable)
                        OutlinedButton(
                          onPressed: loading ? null : onDelete,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: scheme.error,
                          ),
                          child: const Text('Удалить'),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ExpensePanel(
                title: 'Сведения',
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                child: Column(
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          indent: 38,
                          color: scheme.outlineVariant.withValues(alpha: 0.55),
                        ),
                      _InfoRow(
                        icon: rows[i].icon,
                        label: rows[i].label,
                        value: rows[i].value,
                        accent: rows[i].accent,
                      ),
                    ],
                  ],
                ),
              ),
              if (card.isNotEmpty) ...[
                const SizedBox(height: 12),
                ExpenseCardPanel(card: card, onCopy: () => onCopyCard(card)),
              ],
              if (_hasText(expense.comment)) ...[
                const SizedBox(height: 12),
                _CommentCard(text: expense.comment!.trim()),
              ],
              if (receiptAllowed || expense.attachments.isNotEmpty) ...[
                const SizedBox(height: 12),
                ExpenseFilesPanel(
                  expense: expense,
                  viewer: viewer,
                  onOpen: onOpenFile,
                  onDelete: loading ? null : onDeleteFile,
                  onAddReceipt: receiptAllowed && !loading
                      ? onAddReceipt
                      : null,
                ),
              ],
              if (expense.history.isNotEmpty) ...[
                const SizedBox(height: 12),
                ExpenseHistoryPanel(expense: expense, viewer: viewer),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.action,
    required this.label,
    required this.onPressed,
  });

  final ExpenseAction action;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => switch (action) {
    ExpenseAction.reject => OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.error,
      ),
      child: Text(label),
    ),
    ExpenseAction.withdraw ||
    ExpenseAction.close ||
    ExpenseAction.revise ||
    ExpenseAction.unpay ||
    ExpenseAction.unapprove => OutlinedButton(
      onPressed: onPressed,
      child: Text(label),
    ),
    _ => FilledButton(onPressed: onPressed, child: Text(label)),
  };
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.expense});

  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final statusColor = expenseStatusColor(expense.status);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
              statusColor.withValues(alpha: dark ? 0.12 : 0.06),
              scheme.surface,
            ),
            scheme.surface,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: dark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: statusColor.withValues(alpha: dark ? 0.35 : 0.28),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(
                      expenseStatusIcon(expense.status),
                      size: 14,
                      color: statusColor,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      expenseStatusText(expense),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    Icons.calendar_today_rounded,
                    size: 13,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    formatExpenseDate(expense.date),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Divider(
            height: 22,
            thickness: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.65),
          ),
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: dark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: AppIcon(
                  expensePaymentIcon(expense.paymentMethod),
                  size: 20,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'СУММА',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.7,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.78),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        expense.formattedAmount,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          height: 1.15,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CommentCard extends StatelessWidget {
  const _CommentCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: dark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: AppIcon(
                  Icons.chat_bubble_outline_rounded,
                  size: 15,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'КОММЕНТАРИЙ',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(
                alpha: dark ? 0.35 : 0.45,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 3,
                    color: scheme.primary.withValues(alpha: 0.5),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: SelectableText(
                        text,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color: scheme.onSurface.withValues(alpha: 0.92),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = accent;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: tint != null
                  ? tint.withValues(alpha: dark ? 0.2 : 0.12)
                  : scheme.surfaceContainerHighest.withValues(
                      alpha: dark ? 0.5 : 0.7,
                    ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: AppIcon(
              icon,
              size: 15,
              color: tint ?? scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: tint ?? scheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
