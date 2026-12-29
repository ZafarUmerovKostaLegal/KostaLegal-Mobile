import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../domain/entities/expense.dart';
import '../../domain/expense_money.dart';
import '../../domain/expense_permissions.dart';
import '../expense_ui.dart';
import 'expense_files.dart';

class ExpensePanel extends StatelessWidget {
  const ExpensePanel({
    super.key,
    required this.title,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  final String title;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class ExpenseCardPanel extends StatelessWidget {
  const ExpenseCardPanel({super.key, required this.card, required this.onCopy});

  final String card;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) => ExpensePanel(
    title: 'Карта для возмещения',
    child: Row(
      children: [
        Expanded(
          child: Text(
            formatExpenseCard(card),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        IconButton(
          onPressed: onCopy,
          tooltip: 'Копировать номер карты',
          icon: const AppIcon(Icons.copy_rounded, size: 19),
        ),
      ],
    ),
  );
}

class ExpenseFilesPanel extends StatelessWidget {
  const ExpenseFilesPanel({
    super.key,
    required this.expense,
    required this.viewer,
    required this.onOpen,
    required this.onDelete,
    required this.onAddReceipt,
  });

  final Expense expense;
  final ExpenseViewer viewer;
  final ValueChanged<ExpenseAttachment> onOpen;
  final ValueChanged<ExpenseAttachment>? onDelete;
  final VoidCallback? onAddReceipt;

  @override
  Widget build(BuildContext context) => ExpensePanel(
    title: 'Документы',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final file in expense.attachments)
          ExpenseFileRow(
            name: file.name,
            size: file.size,
            note: file.kind.label,
            onOpen: () => onOpen(file),
            onRemove:
                onDelete != null && canDeleteExpenseFile(expense, file, viewer)
                ? () => onDelete!(file)
                : null,
          ),
        if (expense.attachments.isEmpty) const AppHint('Файлов пока нет'),
        if (onAddReceipt != null &&
            expense.attachments.length < expenseAttachmentMaxCount) ...[
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: onAddReceipt,
            style: appButtonStyle,
            icon: const AppIcon(Icons.attach_file_rounded, size: 18),
            label: const Text('Прикрепить квитанцию'),
          ),
        ],
      ],
    ),
  );
}

class ExpenseHistoryPanel extends StatelessWidget {
  const ExpenseHistoryPanel({
    super.key,
    required this.expense,
    required this.viewer,
  });

  final Expense expense;
  final ExpenseViewer viewer;

  String? _name(int id) {
    if (id == viewer.id) return 'Вы';
    if (id == expense.createdByUserId) return expense.authorName;
    for (final person in [expense.approvedBy, expense.paidBy]) {
      if (person?.id == id) return person!.name;
    }
    return null;
  }

  String _when(DateTime at) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${formatExpenseDate(at)}, ${two(at.hour)}:${two(at.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExpensePanel(
      title: 'История',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final step in expense.history.reversed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppIcon(
                    expenseStatusIcon(step.status),
                    size: 18,
                    color: context.readableInk(expenseStatusColor(step.status)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.status.label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.onSurface,
                          ),
                        ),
                        AppHint(
                          [
                            if (step.at case final at?) _when(at),
                            ?_name(step.userId),
                          ].join(' · '),
                        ),
                        if ((step.comment ?? '').trim().isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              step.comment!.trim(),
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.4,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
