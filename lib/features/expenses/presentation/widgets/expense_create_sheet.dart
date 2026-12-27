import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/entities/expense.dart';
import '../../domain/expenses_workflow.dart';
import '../bloc/expenses_bloc.dart';
import '../bloc/expenses_event.dart';
import '../bloc/expenses_state.dart';
import '../expense_ui.dart';

class ExpenseCreateSheet extends StatefulWidget {
  const ExpenseCreateSheet({super.key, this.expense});

  final Expense? expense;

  @override
  State<ExpenseCreateSheet> createState() => _ExpenseCreateSheetState();
}

class _ExpenseCreateSheetState extends State<ExpenseCreateSheet> {
  late final _amount = TextEditingController(
    text: switch (widget.expense?.amount) {
      null => '',
      final value when value.truncateToDouble() == value =>
        value.toStringAsFixed(0),
      final value => '$value',
    },
  );
  late final _description = TextEditingController(
    text: widget.expense?.description,
  );
  late final _comment = TextEditingController(text: widget.expense?.comment);
  late DateTime? _date = widget.expense == null
      ? DateTime.now()
      : widget.expense!.date;
  Object? _requestId;
  String? _error;

  bool get _submitting => _requestId != null;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _comment.dispose();
    super.dispose();
  }

  void _submit() {
    if (_submitting) return;
    final amount = double.tryParse(
      _amount.text
          .trim()
          .replaceAll(RegExp(r'[\s\u00a0]'), '')
          .replaceAll(',', '.'),
    );
    final description = _description.text;
    if (!ExpensesWorkflow.isValidDraft(amount, description)) {
      setState(() => _error = ExpensesWorkflow.invalidDraftMessage);
      return;
    }

    final requestId = Object();
    setState(() {
      _requestId = requestId;
      _error = null;
    });
    final expense = widget.expense;
    context.read<ExpensesBloc>().add(
      expense == null
          ? ExpensesCreateSubmitted(
              amount: amount!,
              description: description,
              date: _date ?? DateTime.now(),
              requestId: requestId,
            )
          : ExpensesUpdateSubmitted(
              id: expense.id,
              params: UpdateExpenseParams(
                amount: amount!,
                description: description,
                date: _date,
                comment: _comment.text,
              ),
              requestId: requestId,
            ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _date ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (mounted && picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final editing = widget.expense != null;

    return BlocListener<ExpensesBloc, ExpensesState>(
      listenWhen: (_, state) =>
          state is ExpensesReady &&
          _submitting &&
          identical(state.createRequestId, _requestId) &&
          !state.busy,
      listener: (context, state) {
        final ready = state as ExpensesReady;
        if (ready.actionError != null) {
          setState(() {
            _requestId = null;
            _error = ready.actionError;
          });
        } else if (ModalRoute.of(context)?.isCurrent ?? false) {
          Navigator.of(context).pop(true);
        }
      },
      child: AppSheetLayout(
        header: AppSheetHeader(
          icon: Icons.receipt_long_outlined,
          caption: 'Заявка на расход',
          title: editing ? 'Изменить расход' : 'Новый расход',
          onClose: _submitting ? null : () => Navigator.of(context).maybePop(),
        ),
        bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _amount,
              enabled: !_submitting,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Сумма (UZS) *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              enabled: !_submitting,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Описание *',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _submitting ? null : _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Дата',
                  border: OutlineInputBorder(),
                ),
                child: Text(formatExpenseDate(_date)),
              ),
            ),
            if (editing) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _comment,
                enabled: !_submitting,
                minLines: 1,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Комментарий',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            if (_error case final error?) ...[
              const SizedBox(height: 10),
              Text(error, style: TextStyle(color: scheme.error, fontSize: 13)),
            ],
          ],
        ),
        footer: AppSheetFooterButtons(
          primaryLabel: editing ? 'Сохранить' : 'Создать',
          onPrimary: _submit,
          busy: _submitting,
        ),
      ),
    );
  }
}
