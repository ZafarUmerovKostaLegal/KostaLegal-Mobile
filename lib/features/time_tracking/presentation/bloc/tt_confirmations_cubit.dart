import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../auth/domain/entities/user.dart';
import '../../domain/entities/tt_partner_confirmation.dart';
import '../../domain/entities/tt_report_filters.dart';
import '../../domain/entities/tt_report_models.dart';
import '../../domain/repositories/tt_admin_repositories.dart';
import '../../domain/tt_report_logic.dart';

class TtConfirmationsState extends Equatable {
  const TtConfirmationsState({
    this.items = const [],
    this.loaded = false,
    this.loading = false,
    this.loadingMore = false,
    this.error,
    this.search = '',
    this.busy = const {},
    this.allScope = false,
    this.priority,
    this.counts,
    this.page = 1,
    this.total = 0,
    this.hasMore = false,
    this.archive = false,
    this.from = '',
    this.to = '',
    this.partnerId,
    this.message,
    this.messageId = 0,
    this.changes = 0,
  });

  final List<TtPartnerConfirmation> items;
  final bool loaded;
  final bool loading;
  final bool loadingMore;
  final String? error;
  final String search;
  final Set<String> busy;
  final bool allScope;
  final TtReviewPriority? priority;
  final TtPriorityCounts? counts;
  final int page;
  final int total;
  final bool hasMore;
  final bool archive;
  final String from;
  final String to;
  final int? partnerId;
  final String? message;
  final int messageId;
  final int changes;

  List<TtPartnerConfirmation> get visible =>
      ttFilterConfirmations(items, query: search, partnerId: partnerId);

  TtConfirmationsState copyWith({
    List<TtPartnerConfirmation>? items,
    bool? loaded,
    bool? loading,
    bool? loadingMore,
    String? Function()? error,
    String? search,
    Set<String>? busy,
    bool? allScope,
    TtReviewPriority? Function()? priority,
    TtPriorityCounts? Function()? counts,
    int? page,
    int? total,
    bool? hasMore,
    bool? archive,
    String? from,
    String? to,
    int? Function()? partnerId,
    String? message,
    bool changed = false,
  }) => TtConfirmationsState(
    items: items ?? this.items,
    loaded: loaded ?? this.loaded,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error == null ? this.error : error(),
    search: search ?? this.search,
    busy: busy ?? this.busy,
    allScope: allScope ?? this.allScope,
    priority: priority == null ? this.priority : priority(),
    counts: counts == null ? this.counts : counts(),
    page: page ?? this.page,
    total: total ?? this.total,
    hasMore: hasMore ?? this.hasMore,
    archive: archive ?? this.archive,
    from: from ?? this.from,
    to: to ?? this.to,
    partnerId: partnerId == null ? this.partnerId : partnerId(),
    message: message ?? this.message,
    messageId: message == null ? messageId : messageId + 1,
    changes: changed ? changes + 1 : changes,
  );

  @override
  List<Object?> get props => [
    items,
    loaded,
    loading,
    loadingMore,
    error,
    search,
    busy,
    allScope,
    priority,
    counts,
    page,
    total,
    hasMore,
    archive,
    from,
    to,
    partnerId,
    messageId,
    changes,
  ];
}

abstract class TtConfirmationsCubit extends Cubit<TtConfirmationsState> {
  TtConfirmationsCubit(this.reports, this.user, super.initial);

  final TtReportsRepository reports;
  final User? user;
  int request = 0;

  Future<void> load();

  void search(String text) => emit(state.copyWith(search: text));

  void commentsChanged(String id, List<TtReportComment> comments) => emit(
    state.copyWith(
      items: [
        for (final item in state.items)
          item.id == id ? item.withComments(comments) : item,
      ],
    ),
  );

  Future<void> delete(TtPartnerConfirmation item) => run(
    item,
    () => reports.deleteConfirmation(item.id),
    (_) => 'Отчёт удалён',
  );

  Future<TtReportFile?> export(TtPartnerConfirmation item) async {
    if (state.busy.contains(item.id)) return null;
    emit(state.copyWith(busy: {...state.busy, item.id}));
    try {
      return await reports.exportReport(
        TtReportPreviewArgs.ofConfirmation(
          item,
        ).filters.query(projectIds: [item.projectId]),
        TtExportFormat.xlsx,
      );
    } catch (e) {
      if (!isClosed) emit(state.copyWith(message: userErrorText(e)));
      return null;
    } finally {
      if (!isClosed) {
        emit(state.copyWith(busy: {...state.busy}..remove(item.id)));
      }
    }
  }

  Future<void> run<T>(
    TtPartnerConfirmation item,
    Future<T> Function() action,
    String Function(T result) done,
  ) async {
    if (state.busy.contains(item.id)) return;
    emit(state.copyWith(busy: {...state.busy, item.id}));
    try {
      final result = await action();
      if (isClosed) return;
      emit(state.copyWith(message: done(result), changed: true));
      await load();
    } catch (e) {
      if (!isClosed) emit(state.copyWith(message: userErrorText(e)));
    } finally {
      if (!isClosed) {
        emit(state.copyWith(busy: {...state.busy}..remove(item.id)));
      }
    }
  }
}

class TtPendingReportsCubit extends TtConfirmationsCubit {
  TtPendingReportsCubit({required TtReportsRepository reports, User? user})
    : super(reports, user, const TtConfirmationsState());

  bool get canViewAll => canViewAllReviewReports(user);

  Future<TtPendingPage> _fetch(int page) => reports.listPendingConfirmations(
    allScope: state.allScope,
    priority: state.priority,
    page: page,
  );

  @override
  Future<void> load() async {
    final current = ++request;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final res = await _fetch(1);
      if (isClosed || current != request) return;
      emit(
        state.copyWith(
          items: res.items,
          counts: () => res.counts,
          page: res.page,
          total: res.total,
          hasMore: res.hasMore,
          loading: false,
          loadingMore: false,
          loaded: true,
        ),
      );
    } catch (e) {
      if (isClosed || current != request) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<void> loadMore() async {
    if (state.loadingMore || !state.hasMore) return;
    final current = request;
    emit(state.copyWith(loadingMore: true));
    try {
      final res = await _fetch(state.page + 1);
      if (isClosed || current != request) return;
      emit(
        state.copyWith(
          items: [...state.items, ...res.items],
          page: res.page,
          total: res.total,
          hasMore: res.hasMore,
          loadingMore: false,
        ),
      );
    } catch (e) {
      if (isClosed || current != request) return;
      emit(state.copyWith(loadingMore: false, message: userErrorText(e)));
    }
  }

  Future<void> setScope({required bool all}) async {
    if (all == state.allScope) return;
    emit(state.copyWith(allScope: all, items: const []));
    await load();
  }

  Future<void> filterPriority(TtReviewPriority? priority) async {
    if (priority == state.priority) return;
    emit(state.copyWith(priority: () => priority, items: const []));
    await load();
  }

  Future<void> sign(TtPartnerConfirmation item) => run(
    item,
    () => reports.confirm(item.id),
    (result) => result.isFullyConfirmed
        ? 'Отчёт полностью подтверждён всеми партнёрами'
        : 'Подпись поставлена',
  );

  Future<void> changePriority(
    TtPartnerConfirmation item,
    TtReviewPriority priority,
  ) => item.priority == priority
      ? Future.value()
      : run(
          item,
          () => reports.setPriority(item.id, priority),
          (_) => 'Приоритет: ${priority.label.toLowerCase()}',
        );
}

class TtConfirmedReportsCubit extends TtConfirmationsCubit {
  TtConfirmedReportsCubit({
    required TtReportsRepository reports,
    required this.today,
    User? user,
  }) : super(
         reports,
         user,
         TtConfirmationsState(
           from: ttYearToDate(today).from,
           to: ttYearToDate(today).to,
         ),
       );

  final DateTime today;

  bool get isDefaultPeriod {
    final ytd = ttYearToDate(today);
    return state.from == ytd.from && state.to == ytd.to;
  }

  @override
  Future<void> load() async {
    final current = ++request;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final items = state.archive
          ? await reports.listConfirmedConfirmations(
              before: ttYearToDate(today).archiveBefore,
            )
          : await reports.listConfirmedConfirmations(
              dateFrom: state.from,
              dateTo: state.to,
            );
      if (isClosed || current != request) return;
      items.sort((a, b) => b.dateTo.compareTo(a.dateTo));
      emit(
        state.copyWith(
          items: items,
          total: items.length,
          loading: false,
          loaded: true,
        ),
      );
    } catch (e) {
      if (isClosed || current != request) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<void> showArchive({required bool archive}) async {
    if (archive == state.archive) return;
    emit(
      state.copyWith(archive: archive, items: const [], partnerId: () => null),
    );
    await load();
  }

  Future<void> setPeriod(String from, String to) async {
    emit(state.copyWith(from: from, to: to));
    await load();
  }

  Future<void> resetPeriod() {
    final ytd = ttYearToDate(today);
    return setPeriod(ytd.from, ytd.to);
  }

  void filterPartner(int? id) => emit(state.copyWith(partnerId: () => id));

  Future<void> revoke(TtPartnerConfirmation item, int partnerId) => run(
    item,
    () => reports.revokeSignature(item.id, partnerId),
    (_) => 'Подпись отозвана',
  );
}
