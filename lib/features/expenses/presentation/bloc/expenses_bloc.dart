import 'dart:async';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_form.dart';
import '../../domain/expense_permissions.dart';
import '../../domain/expenses_workflow.dart';
import '../../domain/repositories/expenses_repository.dart';
import 'expense_form_cubit.dart';
import 'expenses_event.dart';
import 'expenses_state.dart';

class ExpensesBloc extends Bloc<ExpensesEvent, ExpensesState> {
  ExpensesBloc({required ExpensesRepository repository})
    : _repository = repository,
      _workflow = ExpensesWorkflow(repository),
      super(const ExpensesInitial()) {
    on<ExpensesEvent>(_onEvent);
  }

  final ExpensesRepository _repository;
  final ExpensesWorkflow _workflow;
  Future<void> _lastOperation = Future.value();
  bool _writePending = false;
  int _authUserId = 0;
  String? _role;
  String? _position;
  ExpenseSection _initialSection = ExpenseSection.company;

  bool get _canModerate => ExpenseAccess.canModerate(_role, _position);

  Future<void> _onEvent(
    ExpensesEvent event,
    Emitter<ExpensesState> emit,
  ) async {
    if (event is ExpensesCountsRequested) return _onCounts(emit);
    final writing =
        event is ExpensesReceiptsAdded ||
        event is ExpensesFileDeleted ||
        event is ExpensesDeleteSubmitted ||
        event is ExpensesActionSubmitted;
    if (writing && _writePending) return;
    if (writing) _writePending = true;
    final previous = _lastOperation;
    final done = Completer<void>();
    _lastOperation = done.future;
    try {
      await previous;
      if (emit.isDone) return;
      switch (event) {
        case ExpensesStarted():
          await _onStarted(event, emit);
        case ExpensesRefreshed():
          await _onRefreshed(event, emit);
        case ExpensesStatusFilterChanged():
          await _onStatusFilter(event, emit);
        case ExpensesSectionChanged():
          await _onSection(event, emit);
        case ExpensesFiltersChanged():
          await _onFilters(event, emit);
        case ExpensesSaved():
          await _onSaved(event, emit);
        case ExpensesReceiptsAdded():
          await _onReceipts(event, emit);
        case ExpensesFileDeleted():
          await _onFileDeleted(event, emit);
        case ExpensesDeleteSubmitted():
          await _onDelete(event, emit);
        case ExpensesActionSubmitted():
          await _onAction(event, emit);
        case ExpensesDetailRequested():
          await _onDetail(event, emit);
        case ExpensesMoreRequested():
          await _onMore(emit);
      }
    } finally {
      if (writing) _writePending = false;
      done.complete();
    }
  }

  Future<void> _onStarted(
    ExpensesStarted event,
    Emitter<ExpensesState> emit,
  ) async {
    _authUserId = event.authUserId;
    _role = event.role;
    _position = event.position;
    final allowed = ExpenseAccess.visibleSections(_role, _position);
    _initialSection = allowed.contains(event.section)
        ? event.section
        : ExpenseSection.company;
    final approvalsFuture = _fetchApprovalsCount();
    await _loadList(
      emit,
      status: _initialSection.hasStatusFilter ? event.status : null,
    );
    await _applyApprovalsCount(emit, approvalsFuture);
  }

  Future<void> _onRefreshed(
    ExpensesRefreshed event,
    Emitter<ExpensesState> emit,
  ) async {
    final snapshot = state;
    final current = snapshot is ExpensesReady ? snapshot : null;
    final approvalsFuture = _fetchApprovalsCount();
    await _loadList(emit, current: current, status: current?.statusFilter);
    await _applyApprovalsCount(emit, approvalsFuture);
  }

  Future<void> _onSection(
    ExpensesSectionChanged event,
    Emitter<ExpensesState> emit,
  ) async {
    final current = state;
    if (current is! ExpensesReady || current.section == event.section) return;
    if (!current.sections.contains(event.section)) return;
    await _loadList(
      emit,
      current: current,
      section: event.section,
      filters: current.filters.forSection(event.section),
      status: null,
      switchingSection: true,
    );
  }

  Future<void> _onFilters(
    ExpensesFiltersChanged event,
    Emitter<ExpensesState> emit,
  ) async {
    final current = state;
    if (current is! ExpensesReady) return;
    final filters = event.filters.forSection(current.section);
    if (filters == current.filters) return;
    await _loadList(
      emit,
      current: current,
      filters: filters,
      status: current.statusFilter,
    );
  }

  Future<Either<Failure, ExpensesListResult>?> _fetchApprovalsCount() {
    if (!_canModerate) {
      return Future<Either<Failure, ExpensesListResult>?>.value();
    }
    return _repository.listPage(
      const ExpenseFilters().query(ExpenseSection.approvals, limit: 1),
    );
  }

  Future<void> _applyApprovalsCount(
    Emitter<ExpensesState> emit,
    Future<Either<Failure, ExpensesListResult>?> pending,
  ) async {
    final result = await pending;
    if (result == null) return;
    final current = state;
    if (current is! ExpensesReady) return;
    result.fold((_) {}, (page) {
      if (page.total == current.approvalsCount) return;
      emit(
        current.copyWith(
          approvalsCount: page.total,
          clearMessage: true,
          clearError: true,
        ),
      );
    });
  }

  Future<void> _onStatusFilter(
    ExpensesStatusFilterChanged event,
    Emitter<ExpensesState> emit,
  ) async {
    final current = state;
    if (current is! ExpensesReady) return;
    await _loadList(emit, current: current, status: event.status);
  }

  Future<void> _loadList(
    Emitter<ExpensesState> emit, {
    ExpensesReady? current,
    String? status,
    ExpenseSection? section,
    ExpenseFilters? filters,
    bool switchingSection = false,
  }) async {
    final targetSection = section ?? current?.section ?? _initialSection;
    final targetFilters = filters ?? current?.filters ?? const ExpenseFilters();
    final cleared = current?.copyWith(
      clearError: true,
      clearMessage: true,
      clearCashError: true,
    );
    emit(
      cleared?.copyWith(
            section: targetSection,
            filters: targetFilters,
            statusFilter: status,
            clearStatusFilter: status == null,
            items: switchingSection ? const [] : null,
            clearTotals: switchingSection,
            refreshing: true,
          ) ??
          const ExpensesLoading(),
    );

    if (!targetSection.isList) {
      final result = await _repository.cash(search: targetFilters.search);
      final base =
          cleared ??
          ExpensesReady(
            authUserId: _authUserId,
            role: _role,
            position: _position,
            items: const [],
          );
      result.fold(
        (f) => emit(
          base.copyWith(
            section: targetSection,
            filters: targetFilters,
            clearStatusFilter: true,
            items: const [],
            cashError: f.message,
          ),
        ),
        (cash) => emit(
          base.copyWith(
            section: targetSection,
            filters: targetFilters,
            clearStatusFilter: true,
            items: const [],
            cash: cash,
          ),
        ),
      );
      return;
    }

    final result = await _repository.listPage(
      targetFilters.query(targetSection, status: status),
    );
    result.fold(
      (f) => emit(
        cleared?.copyWith(actionError: f.message) ?? ExpensesFailure(f.message),
      ),
      (page) {
        final items = _scoped(targetSection, page.items);
        emit(
          (cleared ??
                  ExpensesReady(
                    authUserId: _authUserId,
                    role: _role,
                    position: _position,
                    items: const [],
                  ))
              .copyWith(
                section: targetSection,
                filters: targetFilters,
                items: items,
                total: _visibleTotal(page.items.length, items.length, page),
                offset: page.items.length,
                available: page.total,
                counts: switchingSection ? const {} : null,
                totalAmountUzs: page.totalAmountUzs,
                clearAmount: page.totalAmountUzs == null,
                statusFilter: status,
                clearStatusFilter: status == null,
              ),
        );
      },
    );
  }

  static int _visibleTotal(int fetched, int shown, ExpensesListResult page) =>
      (page.total - fetched + shown).clamp(shown, 1 << 31);

  List<Expense> _scoped(ExpenseSection section, List<Expense> items) =>
      switch (section) {
        ExpenseSection.company
            when ExpenseAccess.canViewShared(_role, _position) =>
          items.where((e) => !belongsToCorporateCard(e)).toList(),
        ExpenseSection.corporateCard =>
          items.where(belongsToCorporateCard).toList(),
        _ => items,
      };

  Future<ExpensesReady?> _reloadItems(ExpensesReady current) async {
    if (!current.section.isList) return current;
    final listed = await _repository.listPage(
      current.filters.query(
        current.section,
        status: current.statusFilter,
        limit: current.offset.clamp(expensesPageSize, 2 * expensesPageSize),
      ),
    );
    return listed.fold((_) => null, (page) {
      final items = _scoped(current.section, page.items);
      return current.copyWith(
        items: items,
        total: _visibleTotal(page.items.length, items.length, page),
        offset: page.items.length,
        available: page.total,
      );
    });
  }

  Future<void> _onMore(Emitter<ExpensesState> emit) async {
    final current = state;
    if (current is! ExpensesReady || !current.hasMore) return;
    final base = current.copyWith(clearError: true, clearMessage: true);
    emit(base.copyWith(loadingMore: true));
    final result = await _repository.listPage(
      current.filters.query(
        current.section,
        status: current.statusFilter,
        skip: current.offset,
      ),
    );
    result.fold((f) => emit(base.copyWith(actionError: f.message)), (page) {
      final known = {for (final item in current.items) item.id};
      final items = [
        ...current.items,
        for (final item in _scoped(current.section, page.items))
          if (known.add(item.id)) item,
      ];
      final offset = current.offset + page.items.length;
      emit(
        base.copyWith(
          items: items,
          total: _visibleTotal(offset, items.length, page),
          offset: offset,
          available: page.items.isEmpty ? offset : page.total,
        ),
      );
    });
  }

  Future<void> _onCounts(Emitter<ExpensesState> emit) async {
    final current = state;
    if (current is! ExpensesReady || !current.section.hasStatusFilter) return;
    final section = current.section;
    final filters = current.filters;
    final pages = await Future.wait([
      for (final (status, _) in expenseStatusFilters)
        _repository.listPage(filters.query(section, status: status, limit: 1)),
    ]);
    if (emit.isDone) return;
    final latest = state;
    if (latest is! ExpensesReady ||
        latest.section != section ||
        latest.filters != filters) {
      return;
    }
    emit(
      latest.copyWith(
        actionError: latest.actionError,
        actionMessage: latest.actionMessage,
        deletedId: latest.deletedId,
        loadingMore: latest.loadingMore,
        counts: {
          for (final (index, (status, _)) in expenseStatusFilters.indexed)
            ?status: ?pages[index].fold((_) => null, (page) => page.total),
          null: ?pages.first.fold((_) => null, (page) => page.total),
        },
      ),
    );
  }

  Future<Either<Failure, List<ExpensePerson>>> authors() =>
      _repository.authors();

  Future<Either<Failure, List<ExpensePerson>>> partners() =>
      _repository.partners();

  ExpenseFormCubit form(ExpenseFormScope scope, {Expense? expense}) =>
      ExpenseFormCubit(repository: _repository, scope: scope, expense: expense);

  Future<Either<Failure, List<ExpenseProjectOption>>> projects() =>
      _repository.projects();

  Future<Either<Failure, Uint8List>> attachmentFile(
    String id,
    String attachmentId,
  ) => _repository.attachmentFile(id, attachmentId);

  Future<void> _onSaved(
    ExpensesSaved event,
    Emitter<ExpensesState> emit,
  ) async {
    final current = state;
    if (current is! ExpensesReady) return;
    final approvals = _fetchApprovalsCount();
    final listed = await _reloadItems(current);
    emit(
      (listed ?? current).copyWith(
        items: listed?.items ?? _applyWriteToList(current, event.expense),
        selected: event.expense,
        clearDetailError: true,
        clearError: true,
        clearMessage: true,
      ),
    );
    await _applyApprovalsCount(emit, approvals);
  }

  Future<void> _onReceipts(
    ExpensesReceiptsAdded event,
    Emitter<ExpensesState> emit,
  ) => _write(
    emit,
    run: () => _uploadReceipts(event),
    message: event.files.length > 1
        ? 'Квитанции прикреплены'
        : 'Квитанция прикреплена',
    selectResult: true,
  );

  Future<Either<Failure, Expense>> _uploadReceipts(
    ExpensesReceiptsAdded event,
  ) async {
    Either<Failure, Expense> last = const Left(
      ServerFailure('Файлы не выбраны'),
    );
    for (final (index, (:path, :name)) in event.files.indexed) {
      last = await _repository.uploadAttachment(
        id: event.id,
        filePath: path,
        fileName: name,
        kind: ExpenseFileKind.receipt,
      );
      if (last.isLeft()) {
        if (index > 0) add(ExpensesDetailRequested(event.id));
        break;
      }
    }
    return last;
  }

  Future<void> _onFileDeleted(
    ExpensesFileDeleted event,
    Emitter<ExpensesState> emit,
  ) => _write(
    emit,
    run: () => _repository.deleteAttachment(event.id, event.attachmentId),
    message: 'Файл удалён',
    selectResult: true,
  );

  Future<void> _onDelete(
    ExpensesDeleteSubmitted event,
    Emitter<ExpensesState> emit,
  ) async {
    final current = state;
    if (current is! ExpensesReady) return;
    final pending = current.copyWith(
      busy: true,
      clearError: true,
      clearMessage: true,
    );
    emit(pending);
    final result = await _repository.delete(event.id);
    await result.fold(
      (f) async => emit(pending.copyWith(busy: false, actionError: f.message)),
      (_) async {
        final listed = await _reloadItems(current);
        emit(
          pending.copyWith(
            items: [
              for (final item in listed?.items ?? current.items)
                if (item.id != event.id) item,
            ],
            total: listed?.total,
            offset: listed?.offset,
            available: listed?.available,
            clearSelected: true,
            clearDetailError: true,
            busy: false,
            actionMessage: 'Расход удалён',
            deletedId: event.id,
          ),
        );
      },
    );
    await _applyApprovalsCount(emit, _fetchApprovalsCount());
  }

  Future<void> _onAction(
    ExpensesActionSubmitted event,
    Emitter<ExpensesState> emit,
  ) async {
    await _write(
      emit,
      run: () => _workflow.submitAction(
        id: event.id,
        action: event.action,
        reason: event.reason,
      ),
      message: '${event.action.label}: готово',
      selectResult: true,
    );
    await _applyApprovalsCount(emit, _fetchApprovalsCount());
  }

  Future<void> _write(
    Emitter<ExpensesState> emit, {
    required Future<Either<Failure, Expense>> Function() run,
    required String message,
    required bool selectResult,
  }) async {
    final current = state;
    if (current is! ExpensesReady) return;
    final pending = current.copyWith(
      busy: true,
      clearError: true,
      clearMessage: true,
    );
    emit(pending);
    final result = await run();
    await result.fold(
      (f) async => emit(pending.copyWith(busy: false, actionError: f.message)),
      (updated) async {
        final listed = await _reloadItems(current);
        emit(
          pending.copyWith(
            items: listed?.items ?? _applyWriteToList(current, updated),
            total: listed?.total,
            offset: listed?.offset,
            available: listed?.available,
            selected: selectResult ? updated : null,
            clearDetailError: selectResult,
            busy: false,
            actionMessage: message,
          ),
        );
      },
    );
  }

  Future<void> _onDetail(
    ExpensesDetailRequested event,
    Emitter<ExpensesState> emit,
  ) async {
    final current = state;
    if (current is ExpensesReady) {
      final existing = current.itemById(event.id);
      final pending = current.copyWith(
        selected: existing,
        clearSelected: existing == null,
        detailLoading: true,
        clearDetailError: true,
        clearError: true,
        clearMessage: true,
      );
      emit(pending);
      final result = await _repository.getById(event.id);
      result.fold(
        (f) => emit(
          pending.copyWith(detailLoading: false, detailError: f.message),
        ),
        (item) => emit(
          pending.copyWith(
            selected: item,
            detailLoading: false,
            items: current.items.any((expense) => expense.id == item.id)
                ? _applyWriteToList(current, item)
                : current.items,
          ),
        ),
      );
      return;
    }

    emit(const ExpensesLoading());
    final result = await _repository.getById(event.id);
    result.fold(
      (f) => emit(ExpensesFailure(f.message)),
      (item) => emit(
        ExpensesReady(
          authUserId: _authUserId,
          role: _role,
          position: _position,
          items: [item],
          selected: item,
        ),
      ),
    );
  }

  static List<Expense> _applyWriteToList(
    ExpensesReady current,
    Expense updated,
  ) {
    final items = List<Expense>.of(current.items);
    final index = items.indexWhere((item) => item.id == updated.id);
    final own = isEmployeePersonalFundsPayout(updated);
    final approved = updated.status == ExpenseStatus.approved;
    final matches = switch (current.statusFilter) {
      null => true,
      awaitingReimbursementStatus => approved && own,
      awaitingPaymentStatus => approved && !own && updated.isReimbursable,
      final status => status == updated.status.apiValue,
    };
    if (index >= 0) {
      if (matches) {
        items[index] = updated;
      } else {
        items.removeAt(index);
      }
    } else if (matches) {
      items.insert(0, updated);
    }
    return items;
  }
}
