import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/failures.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expenses_workflow.dart';
import '../../domain/repositories/expenses_repository.dart';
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
    final writing =
        event is ExpensesCreateSubmitted ||
        event is ExpensesUpdateSubmitted ||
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
        case ExpensesCreateSubmitted():
          await _onCreate(event, emit);
        case ExpensesUpdateSubmitted():
          await _onUpdate(event, emit);
        case ExpensesDeleteSubmitted():
          await _onDelete(event, emit);
        case ExpensesActionSubmitted():
          await _onAction(event, emit);
        case ExpensesDetailRequested():
          await _onDetail(event, emit);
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
    await _loadList(emit);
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
      clearCreateRequestId: true,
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
        final (items, total) = _scoped(targetSection, page);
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
                total: total,
                totalAmountUzs: page.totalAmountUzs,
                clearAmount: page.totalAmountUzs == null,
                statusFilter: status,
                clearStatusFilter: status == null,
              ),
        );
      },
    );
  }

  (List<Expense>, int) _scoped(
    ExpenseSection section,
    ExpensesListResult page,
  ) {
    final List<Expense> items;
    switch (section) {
      case ExpenseSection.company:
        items = ExpenseAccess.canViewShared(_role, _position)
            ? page.items.where((e) => !belongsToCorporateCard(e)).toList()
            : page.items;
      case ExpenseSection.corporateCard:
        items = page.items.where(belongsToCorporateCard).toList();
      default:
        items = page.items;
    }
    final hidden = page.items.length - items.length;
    return (items, (page.total - hidden).clamp(items.length, 1 << 31));
  }

  Future<List<Expense>?> _reloadItems(ExpensesReady current) async {
    if (!current.section.isList) return current.items;
    final listed = await _repository.listPage(
      current.filters.query(current.section, status: current.statusFilter),
    );
    return listed.fold(
      (_) => null,
      (page) => _scoped(current.section, page).$1,
    );
  }

  Future<void> _onCreate(
    ExpensesCreateSubmitted event,
    Emitter<ExpensesState> emit,
  ) => _write(
    emit,
    run: () => _workflow.create(
      CreateExpenseParams(
        amount: event.amount,
        description: event.description,
        date: event.date,
      ),
    ),
    message: 'Заявка создана',
    createRequestId: event.requestId,
    selectResult: false,
  );

  Future<void> _onUpdate(
    ExpensesUpdateSubmitted event,
    Emitter<ExpensesState> emit,
  ) => _write(
    emit,
    run: () => _workflow.update(event.id, event.params),
    message: 'Изменения сохранены',
    createRequestId: event.requestId,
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
      clearCreateRequestId: true,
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
              for (final item in listed ?? current.items)
                if (item.id != event.id) item,
            ],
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
    Object? createRequestId,
  }) async {
    final current = state;
    if (current is! ExpensesReady) return;
    final pending = current.copyWith(
      busy: true,
      clearError: true,
      clearMessage: true,
      createRequestId: createRequestId,
      clearCreateRequestId: createRequestId == null,
    );
    emit(pending);
    final result = await run();
    await result.fold(
      (f) async => emit(pending.copyWith(busy: false, actionError: f.message)),
      (updated) async {
        final listed = await _reloadItems(current);
        emit(
          pending.copyWith(
            items: listed ?? _applyWriteToList(current, updated),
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
        clearCreateRequestId: true,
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
    final matches =
        current.statusFilter == null ||
        current.statusFilter == updated.status.apiValue;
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
