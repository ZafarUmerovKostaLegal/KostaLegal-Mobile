import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/adaptive_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/router/section_page.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/create_on_open.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../domain/entities/expense_sections.dart';
import '../bloc/expenses_bloc.dart';
import '../bloc/expenses_event.dart';
import '../bloc/expenses_state.dart';
import '../widgets/expense_create_sheet.dart';
import '../widgets/expense_filters_sheet.dart';
import '../widgets/expenses_list_body.dart';
import 'expense_detail_page.dart';

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({
    super.key,
    this.section = ExpenseSection.company,
    this.createOnOpen = false,
  });

  final bool createOnOpen;

  final ExpenseSection section;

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

  void _onSection(ExpenseSection section) {
    context.read<ExpensesBloc>().add(ExpensesSectionChanged(section));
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
          child: PageSurface(child: ExpenseDetailPage(expenseId: id)),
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
    final created = await showAppSheet<bool>(
      context: context,
      builder: (_) =>
          BlocProvider.value(value: bloc, child: const ExpenseCreateSheet()),
    );
    if (mounted && created == true) _showMessage('Заявка создана');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (_, state) => _start(state),
      child: BlocConsumer<ExpensesBloc, ExpensesState>(
        listener: (context, state) {
          if (ModalRoute.of(context)?.isCurrent == false) return;
          if (state case ExpensesFailure(:final message)) {
            _showMessage(message);
          } else if (state case ExpensesReady(
            busy: false,
            createRequestId: null,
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
          return Scaffold(
            backgroundColor: Colors.transparent,
            floatingActionButton: canCreate
                ? AppFab.extended(
                    onPressed: state is ExpensesReady && !state.busy
                        ? _openCreate
                        : null,
                    icon: const AppIcon(Icons.add_rounded),
                    label: const Text('Создать'),
                  )
                : null,
            body: ExpensesListBody(
              state: state,
              onRefresh: _refresh,
              onFilterChanged: (status) =>
                  bloc.add(ExpensesStatusFilterChanged(status)),
              onOpen: _openDetail,
              onSection: _onSection,
              onFiltersChanged: (filters) =>
                  bloc.add(ExpensesFiltersChanged(filters)),
              onOpenFilters: _openFilters,
              search: _search,
              onSearchChanged: _onSearch,
              onOpenReport: _reportFor(state),
            ),
          );
        },
      ),
    );
  }
}
