import 'package:equatable/equatable.dart';

import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';

abstract class ExpensesState extends Equatable {
  const ExpensesState();

  @override
  List<Object?> get props => [];
}

class ExpensesInitial extends ExpensesState {
  const ExpensesInitial();
}

class ExpensesLoading extends ExpensesState {
  const ExpensesLoading();
}

class ExpensesReady extends ExpensesState {
  const ExpensesReady({
    required this.authUserId,
    required this.items,
    this.role,
    this.position,
    this.section = ExpenseSection.company,
    this.filters = const ExpenseFilters(),
    this.total,
    this.totalAmountUzs,
    this.approvalsCount,
    this.cash,
    this.cashError,
    this.statusFilter,
    this.selected,
    this.refreshing = false,
    this.busy = false,
    this.detailLoading = false,
    this.detailError,
    this.actionError,
    this.actionMessage,
    this.deletedId,
    this.offset = 0,
    this.available = 0,
    this.loadingMore = false,
    this.counts = const {},
  });

  final int authUserId;
  final String? role;
  final String? position;
  final ExpenseSection section;
  final ExpenseFilters filters;

  final int? total;

  final double? totalAmountUzs;

  final int? approvalsCount;
  final CashLedger? cash;
  final String? cashError;
  final List<Expense> items;
  final String? statusFilter;
  final Expense? selected;
  final bool refreshing;
  final bool busy;
  final bool detailLoading;
  final String? detailError;
  final String? actionError;
  final String? actionMessage;
  final String? deletedId;
  final int offset;
  final int available;
  final bool loadingMore;
  final Map<String?, int> counts;

  bool get hasMore => section.isList && offset < available;

  List<ExpenseSection> get sections =>
      ExpenseAccess.visibleSections(role, position);

  Expense? itemById(String id) {
    if (selected?.id == id) return selected;
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  ExpensesReady copyWith({
    ExpenseSection? section,
    ExpenseFilters? filters,
    int? total,
    double? totalAmountUzs,
    bool clearTotals = false,
    bool clearAmount = false,
    int? approvalsCount,
    CashLedger? cash,
    String? cashError,
    bool clearCashError = false,
    List<Expense>? items,
    String? statusFilter,
    bool clearStatusFilter = false,
    Expense? selected,
    bool clearSelected = false,
    bool? refreshing,
    bool? busy,
    bool? detailLoading,
    String? detailError,
    bool clearDetailError = false,
    String? actionError,
    bool clearError = false,
    String? actionMessage,
    bool clearMessage = false,
    String? deletedId,
    int? offset,
    int? available,
    bool loadingMore = false,
    Map<String?, int>? counts,
  }) {
    return ExpensesReady(
      authUserId: authUserId,
      role: role,
      position: position,
      section: section ?? this.section,
      filters: filters ?? this.filters,
      total: clearTotals ? null : (total ?? this.total),
      totalAmountUzs: clearTotals || clearAmount
          ? null
          : (totalAmountUzs ?? this.totalAmountUzs),
      approvalsCount: approvalsCount ?? this.approvalsCount,
      cash: cash ?? this.cash,
      cashError: clearCashError ? null : (cashError ?? this.cashError),
      items: items ?? this.items,
      statusFilter: clearStatusFilter
          ? null
          : (statusFilter ?? this.statusFilter),
      selected: clearSelected ? null : (selected ?? this.selected),
      refreshing: refreshing ?? this.refreshing,
      busy: busy ?? this.busy,
      detailLoading: detailLoading ?? this.detailLoading,
      detailError: clearDetailError ? null : (detailError ?? this.detailError),
      actionError: clearError ? null : (actionError ?? this.actionError),
      actionMessage: clearMessage
          ? null
          : (actionMessage ?? this.actionMessage),
      deletedId: deletedId,
      offset: offset ?? this.offset,
      available: available ?? this.available,
      loadingMore: loadingMore,
      counts: counts ?? this.counts,
    );
  }

  @override
  List<Object?> get props => [
    authUserId,
    role,
    position,
    section,
    filters,
    total,
    totalAmountUzs,
    approvalsCount,
    cash,
    cashError,
    items,
    statusFilter,
    selected,
    refreshing,
    busy,
    detailLoading,
    detailError,
    actionError,
    actionMessage,
    deletedId,
    offset,
    available,
    loadingMore,
    counts,
  ];
}

class ExpensesFailure extends ExpensesState {
  const ExpensesFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
