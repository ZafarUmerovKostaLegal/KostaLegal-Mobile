import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/files/file_preview_page.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_form.dart';
import '../../domain/expense_money.dart';
import '../../domain/expense_permissions.dart';
import '../bloc/expenses_bloc.dart';
import '../bloc/expenses_event.dart';
import '../bloc/expenses_state.dart';
import '../expense_ui.dart';
import '../widgets/expense_detail_body.dart';
import '../widgets/expense_files.dart';
import '../widgets/expense_form_sheet.dart';
import '../../../../core/widgets/app_sheet.dart';

class ExpenseDetailPage extends StatefulWidget {
  const ExpenseDetailPage({
    super.key,
    required this.expenseId,
    this.device = const PlatformFileDevice(),
  });

  final FileDevice device;

  final String expenseId;

  @override
  State<ExpenseDetailPage> createState() => _ExpenseDetailPageState();
}

class _ExpenseDetailPageState extends State<ExpenseDetailPage> {
  ExpensesBloc get _bloc => context.read<ExpensesBloc>();

  Map<String, ExpenseProjectOption> _projects = const {};
  bool _projectsAsked = false;

  Future<void> _loadProjects() async {
    if (_projectsAsked) return;
    _projectsAsked = true;
    final result = await _bloc.projects();
    if (!mounted) return;
    result.fold(
      (_) {},
      (items) => setState(() => _projects = {for (final p in items) p.id: p}),
    );
  }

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
    final viewer = _viewer;
    final result = await showExpenseForm(
      context,
      cubit: bloc.form(
        expense.expenseType == partnerExpenseType
            ? ExpenseFormScope.partner
            : ExpenseFormScope.company,
        expense: expense,
      ),
      canUseCompanyType: ExpenseAccess.isCompanyExpenseActor(viewer.email),
      canSubmit: isExpenseAuthor(expense, viewer),
      device: widget.device,
    );
    final saved = result.saved;
    if (!mounted || saved == null) return;
    bloc.add(ExpensesSaved(saved));
    _showMessage(
      saved.status == ExpenseStatus.draft
          ? 'Изменения сохранены'
          : expenseSavedMessage(saved),
    );
  }

  ExpenseViewer get _viewer {
    final auth = context.read<AuthBloc>().state;
    if (auth is AuthAuthenticated) {
      return ExpenseViewer(
        id: auth.user.id,
        email: auth.user.email,
        displayName: auth.user.displayName,
        role: auth.user.role,
        position: auth.user.position,
      );
    }
    final state = _bloc.state;
    return state is ExpensesReady
        ? ExpenseViewer(
            id: state.authUserId,
            role: state.role,
            position: state.position,
          )
        : const ExpenseViewer(id: 0);
  }

  Future<void> _addReceipt(Expense expense) async {
    final files = await pickExpenseAttachments(
      context,
      widget.device,
      title: ExpenseFileKind.receipt.label,
    );
    if (!mounted || files.isEmpty) return;
    if (expense.attachments.length + files.length > expenseAttachmentMaxCount) {
      _showMessage(expenseAttachmentCountMessage);
      return;
    }
    _bloc.add(
      ExpensesReceiptsAdded(expense.id, [
        for (final file in files) (path: file.path, name: file.name),
      ]),
    );
  }

  Future<void> _openFile(Expense expense, ExpenseAttachment file) async {
    _showMessage('Открываем «${file.name}»…');
    final result = await _bloc.attachmentFile(expense.id, file.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await result.fold(
      (failure) async => _showMessage(failure.message),
      (bytes) => Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          builder: (_) => FilePreviewPage(
            content: (name: file.name, bytes: bytes),
            device: widget.device,
          ),
        ),
      ),
    );
  }

  Future<void> _deleteFile(Expense expense, ExpenseAttachment file) async {
    final confirmed = await showAppConfirmSheet(
      context: context,
      icon: Icons.delete_outline_rounded,
      caption: 'Расход',
      title: 'Удалить файл?',
      message:
          '«${file.name}» будет удалён из заявки. '
          'Вернуть его можно только повторной загрузкой.',
      confirmLabel: 'Удалить',
      danger: true,
    );
    if (confirmed && mounted) {
      _bloc.add(ExpensesFileDeleted(expense.id, file.id));
    }
  }

  Future<void> _copyCard(String card) async {
    await Clipboard.setData(ClipboardData(text: card));
    if (mounted) _showMessage('Номер карты скопирован');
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
        if (state is ExpensesReady && !state.busy) {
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
    context.watch<AuthBloc>();
    if ((expense.projectId ?? '').isNotEmpty) unawaited(_loadProjects());
    return ExpenseDetailBody(
      expense: expense,
      viewer: _viewer,
      loading: ready.busy || ready.detailLoading,
      error: ready.detailError,
      onRefresh: _refresh,
      onAction: _runAction,
      onEdit: () => _edit(expense),
      onDelete: () => _delete(expense),
      onAddReceipt: () => _addReceipt(expense),
      onOpenFile: (file) => _openFile(expense, file),
      onDeleteFile: (file) => _deleteFile(expense, file),
      onCopyCard: _copyCard,
      projectLabel: switch (_projects[expense.projectId]) {
        final project? => '${project.name} · ${project.client}',
        null => null,
      },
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
