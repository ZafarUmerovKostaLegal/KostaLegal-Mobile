import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/expense.dart';
import '../../domain/expense_permissions.dart';
import '../bloc/expenses_bloc.dart';
import '../bloc/expenses_event.dart';
import '../bloc/expenses_state.dart';
import '../widgets/expense_create_sheet.dart';
import '../widgets/expense_detail_body.dart';
import '../../../../core/widgets/app_sheet.dart';

class ExpenseDetailPage extends StatefulWidget {
  const ExpenseDetailPage({super.key, required this.expenseId});

  final String expenseId;

  @override
  State<ExpenseDetailPage> createState() => _ExpenseDetailPageState();
}

class _ExpenseDetailPageState extends State<ExpenseDetailPage> {
  ExpensesBloc get _bloc => context.read<ExpensesBloc>();

  void _requestDetail() => _bloc.add(ExpensesDetailRequested(widget.expenseId));

  @override
  void initState() {
    super.initState();
    _requestDetail();
  }

  @override
  void didUpdateWidget(covariant ExpenseDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expenseId != oldWidget.expenseId) _requestDetail();
  }

  Future<void> _refresh() async {
    final bloc = _bloc;
    final snapshot = bloc.state;
    final alreadyLoading = snapshot is ExpensesReady && snapshot.detailLoading;
    try {
      final completion = bloc.stream
          .timeout(const Duration(seconds: 15))
          .skipWhile(
            (state) =>
                !alreadyLoading &&
                (state is! ExpensesReady || !state.detailLoading),
          )
          .firstWhere(
            (state) => state is ExpensesReady && !state.detailLoading,
          );
      if (!alreadyLoading) _requestDetail();
      await completion;
    } on StateError {
    } on TimeoutException {}
  }

  Future<void> _runAction(ExpenseAction action) async {
    String? reason;
    if (action.needsReason) {
      reason = await _askReason(action);
      if (!mounted || reason == null || reason.isEmpty) return;
    } else if (action == ExpenseAction.withdraw ||
        action == ExpenseAction.close) {
      final ok = await showAppConfirmSheet(
        context: context,
        icon: action == ExpenseAction.withdraw
            ? Icons.undo_rounded
            : Icons.task_alt_rounded,
        caption: 'Расход',
        title: action.label,
        message: 'Подтвердить действие?',
        confirmLabel: 'Да',
        danger: action == ExpenseAction.withdraw,
      );
      if (!mounted || !ok) return;
    }

    _bloc.add(
      ExpensesActionSubmitted(
        id: widget.expenseId,
        action: action,
        reason: reason,
      ),
    );
  }

  Future<void> _edit(Expense expense) async {
    final bloc = _bloc;
    final saved = await showAppSheet<bool>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: ExpenseCreateSheet(expense: expense),
      ),
    );
    if (saved == true && mounted) _showMessage('Изменения сохранены');
  }

  Future<void> _delete(Expense expense) async {
    final confirmed = await showAppConfirmSheet(
      context: context,
      icon: Icons.delete_outline_rounded,
      caption: 'Расход',
      title: 'Удалить расход?',
      message: '«${expense.title}» будет удалён без возможности восстановить.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (confirmed && mounted) _bloc.add(ExpensesDeleteSubmitted(expense.id));
  }

  void _showMessage(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  void _close() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      context.go(AppRoutes.expenses);
    }
  }

  Future<String?> _askReason(ExpenseAction action) {
    final (title, hint, confirm, icon) = switch (action) {
      ExpenseAction.revise => (
        'Вернуть на доработку',
        'Что нужно исправить или дополнить',
        'Вернуть',
        Icons.edit_note_rounded,
      ),
      ExpenseAction.unpay => (
        'Отменить оплату',
        'Причина отмены оплаты',
        'Отменить оплату',
        Icons.undo_rounded,
      ),
      ExpenseAction.unapprove => (
        'Снять согласование',
        'Причина снятия согласования',
        'Снять',
        Icons.undo_rounded,
      ),
      _ => (
        'Причина отклонения',
        'Укажите причину',
        'Отклонить',
        Icons.block_rounded,
      ),
    };
    return showAppTextPromptSheet(
      context: context,
      icon: icon,
      caption: 'Расход',
      title: title,
      hint: hint,
      confirmLabel: confirm,
      danger: action != ExpenseAction.revise,
      required: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ExpensesBloc, ExpensesState>(
      listener: (context, state) {
        if (ModalRoute.of(context)?.isCurrent == false) return;
        if (state is ExpensesReady &&
            !state.busy &&
            state.createRequestId == null) {
          final message = state.actionError ?? state.actionMessage;
          if (message == null) return;
          _showMessage(message);
          if (state.deletedId == widget.expenseId) _close();
        }
      },
      builder: (context, state) {
        if (state is ExpensesInitial || state is ExpensesLoading) {
          return const Scaffold(body: Center(child: AppSpinner()));
        }
        return Scaffold(body: _buildBody(context, state));
      },
    );
  }

  Widget _buildBody(BuildContext context, ExpensesState state) {
    if (state is ExpensesFailure) return _detailError(state.message);

    final ready = state as ExpensesReady;
    final expense = ready.itemById(widget.expenseId);
    if (expense == null) {
      if (ready.detailLoading) {
        return const Center(child: AppSpinner());
      }
      if (ready.detailError case final error?) return _detailError(error);
      return const Center(child: Text('Заявка не найдена'));
    }
    final auth = context.watch<AuthBloc>().state;
    return ExpenseDetailBody(
      expense: expense,
      viewer: auth is AuthAuthenticated
          ? ExpenseViewer(
              id: auth.user.id,
              email: auth.user.email,
              displayName: auth.user.displayName,
              role: auth.user.role,
              position: auth.user.position,
            )
          : ExpenseViewer(
              id: ready.authUserId,
              role: ready.role,
              position: ready.position,
            ),
      loading: ready.busy || ready.detailLoading,
      error: ready.detailError,
      onRefresh: _refresh,
      onAction: _runAction,
      onEdit: () => _edit(expense),
      onDelete: () => _delete(expense),
    );
  }

  Widget _detailError(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _requestDetail,
            child: const Text('Повторить'),
          ),
        ],
      ),
    ),
  );
}
