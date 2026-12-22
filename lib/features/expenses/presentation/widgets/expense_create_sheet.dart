import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/app_sheet.dart';
import '../../domain/expenses_workflow.dart';
import '../bloc/expenses_bloc.dart';
import '../bloc/expenses_event.dart';
import '../bloc/expenses_state.dart';
import '../expense_ui.dart';

class ExpenseCreateSheet extends StatefulWidget {
  const ExpenseCreateSheet({super.key});

  @override
  State<ExpenseCreateSheet> createState() => _ExpenseCreateSheetState();
}

class _ExpenseCreateSheetState extends State<ExpenseCreateSheet> {
  final _amount = TextEditingController();
  final _description = TextEditingController();
  DateTime _date = DateTime.now();
  Object? _requestId;
  String? _error;

  bool get _submitting => _requestId != null;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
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
    context.read<ExpensesBloc>().add(
      ExpensesCreateSubmitted(
        amount: amount!,
        description: description,
        date: _date,
        requestId: requestId,
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (mounted && picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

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
          title: 'Новый расход',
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
            if (_error case final error?) ...[
              const SizedBox(height: 10),
              Text(error, style: TextStyle(color: scheme.error, fontSize: 13)),
            ],
          ],
        ),
        footer: AppSheetFooterButtons(
          primaryLabel: 'Создать',
          onPrimary: _submit,
          busy: _submitting,
        ),
      ),
    );
  }
}
