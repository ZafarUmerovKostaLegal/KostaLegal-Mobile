import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/files/file_device.dart';
import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/app_toolbar_scaffold.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/router/section_page.dart';
import '../../../../core/widgets/create_on_open.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_form.dart';
import '../bloc/expenses_bloc.dart';
import '../bloc/expenses_event.dart';
import '../bloc/expenses_state.dart';
import '../expense_ui.dart';
import '../widgets/expense_form_sheet.dart';
import '../widgets/expense_filters_sheet.dart';
import '../widgets/expenses_list_body.dart';
import 'expense_detail_page.dart';

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({
    super.key,
    this.section = ExpenseSection.company,
    this.createOnOpen = false,
    this.status,
    this.device = const PlatformFileDevice(),
  });

  final FileDevice device;

  final bool createOnOpen;

  final ExpenseSection section;
  final String? status;

  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> with CreateOnOpen {
  @override
  bool get createOnOpen => widget.createOnOpen;

  final _search = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _start(context.read<AuthBloc>().state);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _start(AuthState auth) {
    if (auth is AuthAuthenticated) {
      context.read<ExpensesBloc>().add(
        ExpensesStarted(
          authUserId: auth.user.id,
          role: auth.user.role,
          position: auth.user.position,
          section: widget.section,
          status: widget.status,
        ),
      );
    }
  }

  ExpensesReady? get _ready {
    final state = context.read<ExpensesBloc>().state;
    return state is ExpensesReady ? state : null;
  }

  void _onSearch(String text) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      final ready = _ready;
      if (!mounted || ready == null) return;
      context.read<ExpensesBloc>().add(
        ExpensesFiltersChanged(ready.filters.copyWith(search: text.trim())),
      );
    });
  }

  Future<void> _pickSection(
    List<ExpenseSection> sections,
    ExpenseSection current,
  ) async {
    final bloc = context.read<ExpensesBloc>();
    final next = await showAppActionSheet<ExpenseSection>(
      context: context,
      icon: Icons.receipt_long_outlined,
      caption: 'Расходы',
      title: 'Раздел',
      actions: [
        for (final section in sections)
          AppSheetActionItem(
            value: section,
            icon: expenseSectionIcon(section),
            label: section.label,
            selected: section == current,
          ),
      ],
    );
    if (next != null && next != current) {
      bloc.add(ExpensesSectionChanged(next));
    }
  }

  AppToolbarRow _toolbar(ExpensesState state) {
    final ready = state is ExpensesReady ? state : null;
    final section = ready?.section ?? ExpenseSection.company;
    final sections = ready?.sections ?? const [ExpenseSection.company];
    return AppToolbarRow(
      search: AppSearchField(
        controller: _search,
        hint: section == ExpenseSection.cash
            ? 'Поиск по записям кассы'
            : 'Описание, номер заявки или автор',
        onChanged: _onSearch,
      ),
      actions: [
        if (sections.length > 1)
          AppDropButton(
            label: section.label,
            tooltip: 'Раздел расходов',
            badge: section == ExpenseSection.approvals
                ? 0
                : ready?.approvalsCount ?? 0,
            onTap: () => _pickSection(sections, section),
          ),
        if (section.isList)
          AppToolButton(
            icon: Icons.tune_rounded,
            tooltip: 'Фильтры',
            badge: ready?.filters.activeCount ?? 0,
            onPressed: _openFilters,
          ),
      ],
    );
  }

  Future<void> _openFilters() async {
    final ready = _ready;
    if (ready == null) return;
    final bloc = context.read<ExpensesBloc>();
    final auth = context.read<AuthBloc>().state;
    final chosen = await showExpenseFiltersSheet(
      context,
      section: ready.section,
      filters: ready.filters,
      companyExpenses: ExpenseAccess.canSeeCompanyExpenses(
        ready.role,
        ready.position,
        auth is AuthAuthenticated ? auth.user.email : null,
      ),
      authors: ExpenseAccess.canModerate(ready.role, ready.position)
          ? bloc.authors
          : null,
      partners: bloc.partners,
    );
    if (chosen != null) bloc.add(ExpensesFiltersChanged(chosen));
  }

  Future<void> _refresh() async {
    final bloc = context.read<ExpensesBloc>();
    bool loading(ExpensesState state) =>
        state is ExpensesLoading ||
        (state is ExpensesReady && state.refreshing);
    final alreadyLoading = loading(bloc.state);
    try {
      final completion = bloc.stream
          .timeout(const Duration(seconds: 15))
          .skipWhile((state) => !alreadyLoading && !loading(state))
          .firstWhere(
            (state) =>
                state is ExpensesFailure ||
                (state is ExpensesReady && !state.refreshing),
          );
      if (!alreadyLoading) bloc.add(const ExpensesRefreshed());
      await completion;
    } on StateError {
    } on TimeoutException {}
  }

  void _openDetail(String id) {
    final bloc = context.read<ExpensesBloc>();
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(AppRoutes.expenseDetailPath(id), extra: bloc);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: bloc,
          child: PageSurface(
            child: ExpenseDetailPage(expenseId: id, device: widget.device),
          ),
        ),
      ),
    );
  }

  VoidCallback? _reportFor(ExpensesState state) {
    if (state is! ExpensesReady ||
        !ExpenseAccess.canModerate(state.role, state.position)) {
      return null;
    }
    final path = switch (state.section) {
      ExpenseSection.partners => AppRoutes.expensesPartnersReport,
      ExpenseSection.company => AppRoutes.expensesReport,
      _ => null,
    };
    return path == null ? null : () => context.push(path);
  }

  Future<void> _openCreate() async {
    final bloc = context.read<ExpensesBloc>();
    final auth = context.read<AuthBloc>().state;
    final snapshot = bloc.state;
    final section = snapshot is ExpensesReady
        ? snapshot.section
        : widget.section;
    final result = await showExpenseForm(
      context,
      cubit: bloc.form(ExpenseFormScope.forSection(section)),
      canUseCompanyType:
          auth is AuthAuthenticated &&
          ExpenseAccess.isCompanyExpenseActor(auth.user.email),
      device: widget.device,
    );
    final saved = result.saved;
    if (!mounted || saved == null) return;
    bloc.add(ExpensesSaved(saved));
    _showMessage(expenseSavedMessage(saved));
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  static bool _settled(ExpensesState state) =>
      state is ExpensesReady && !state.refreshing && !state.busy;

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<AuthBloc, AuthState>(
          listener: (_, state) => _start(state),
        ),
        BlocListener<ExpensesBloc, ExpensesState>(
          listenWhen: (a, b) => !_settled(a) && _settled(b),
          listener: (context, _) =>
              context.read<ExpensesBloc>().add(const ExpensesCountsRequested()),
        ),
      ],
      child: BlocConsumer<ExpensesBloc, ExpensesState>(
        listener: (context, state) {
          if (ModalRoute.of(context)?.isCurrent == false) return;
          if (state case ExpensesFailure(:final message)) {
            _showMessage(message);
          } else if (state case ExpensesReady(
            busy: false,
            actionError: final String message,
          )) {
            _showMessage(message);
          }
        },
        builder: (context, state) {
          final bloc = context.read<ExpensesBloc>();
          final section = state is ExpensesReady
              ? state.section
              : widget.section;
          final canCreate =
              section != ExpenseSection.cash &&
              section != ExpenseSection.approvals;
          if (canCreate && state is ExpensesReady && !state.busy) {
            openCreateOnce(_openCreate);
          }
          return AppToolbarScaffold(
            backgroundColor: Colors.transparent,
            toolbar: _toolbar(state),
            floatingActionButton: canCreate
                ? AppFab(
                    onPressed: state is ExpensesReady && !state.busy
                        ? _openCreate
                        : null,
                    tooltip: 'Создать',
                    child: const AppIcon(Icons.add_rounded),
                  )
                : null,
            body: ExpensesListBody(
              state: state,
              onRefresh: _refresh,
              onFilterChanged: (status) =>
                  bloc.add(ExpensesStatusFilterChanged(status)),
              onOpen: _openDetail,
              onFiltersChanged: (filters) =>
                  bloc.add(ExpensesFiltersChanged(filters)),
              onOpenReport: _reportFor(state),
              onLoadMore: () => bloc.add(const ExpensesMoreRequested()),
            ),
          );
        },
      ),
    );
  }
}
