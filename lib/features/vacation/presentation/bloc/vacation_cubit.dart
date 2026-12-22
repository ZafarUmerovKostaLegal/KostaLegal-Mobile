import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/vacation_models.dart';
import '../../domain/repositories/vacation_repository.dart';
import '../../domain/utils/vacation_logic.dart';

enum VacationTab { home, calendar, inbox, requests }

enum VacationLoad { initial, loading, ready, failure }

class VacationState extends Equatable {
  const VacationState({
    required this.viewer,
    required this.today,
    required this.year,
    this.load = VacationLoad.initial,
    this.refreshing = false,
    this.tab = VacationTab.home,
    this.kinds = fallbackLeaveKinds,
    this.balance,
    this.balanceError,
    this.mine = const [],
    this.inbox = const [],
    this.badge = const LeaveBadge(),
    this.absences = const [],
    this.absenceError,
    this.partners = const [],
    this.busyIds = const {},
    this.error,
    this.message,
    this.messageId = 0,
  });

  final VacationViewer viewer;

  final String today;

  final int year;
  final VacationLoad load;
  final bool refreshing;
  final VacationTab tab;
  final List<LeaveKind> kinds;
  final LeaveBalance? balance;
  final String? balanceError;
  final List<LeaveRequest> mine;
  final List<LeaveRequest> inbox;
  final LeaveBadge badge;
  final List<AbsenceDay> absences;
  final String? absenceError;
  final List<VacationPartner> partners;
  final Set<int> busyIds;
  final String? error;
  final String? message;
  final int messageId;

  bool get canDecide => canDecideVacationRequests(viewer);

  List<VacationTab> get tabs => [
    VacationTab.home,
    VacationTab.calendar,
    if (canDecide) VacationTab.inbox,
    VacationTab.requests,
  ];

  List<LeaveRequest> get awaitingMe =>
      inbox.where((r) => canDecideLeave(r, viewer)).toList();

  int get inboxBadge {
    final local = awaitingMe.length;
    return local > 0 ? local : badge.toDecide;
  }

  int get minePending => mine.where(isAwaitingDecision).length;

  Map<String, List<AbsenceDay>> get absenceIndex => absencesByDate(absences);

  VacationState copyWith({
    int? year,
    VacationLoad? load,
    bool? refreshing,
    VacationTab? tab,
    List<LeaveKind>? kinds,
    LeaveBalance? balance,
    bool clearBalance = false,
    String? balanceError,
    bool clearBalanceError = false,
    List<LeaveRequest>? mine,
    List<LeaveRequest>? inbox,
    LeaveBadge? badge,
    List<AbsenceDay>? absences,
    String? absenceError,
    bool clearAbsenceError = false,
    List<VacationPartner>? partners,
    Set<int>? busyIds,
    String? error,
    bool clearError = false,
    String? message,
  }) {
    return VacationState(
      viewer: viewer,
      today: today,
      year: year ?? this.year,
      load: load ?? this.load,
      refreshing: refreshing ?? this.refreshing,
      tab: tab ?? this.tab,
      kinds: kinds ?? this.kinds,
      balance: clearBalance ? null : balance ?? this.balance,
      balanceError: clearBalanceError
          ? null
          : balanceError ?? this.balanceError,
      mine: mine ?? this.mine,
      inbox: inbox ?? this.inbox,
      badge: badge ?? this.badge,
      absences: absences ?? this.absences,
      absenceError: clearAbsenceError
          ? null
          : absenceError ?? this.absenceError,
      partners: partners ?? this.partners,
      busyIds: busyIds ?? this.busyIds,
      error: clearError ? null : error ?? this.error,
      message: message ?? this.message,
      messageId: message != null ? messageId + 1 : messageId,
    );
  }

  @override
  List<Object?> get props => [
    viewer,
    today,
    year,
    load,
    refreshing,
    tab,
    kinds,
    balance,
    balanceError,
    mine,
    inbox,
    badge,
    absences,
    absenceError,
    partners,
    busyIds,
    error,
    message,
    messageId,
  ];
}

String _errorText(Object e) {
  final text = e.toString().replaceFirst('Exception: ', '').trim();
  return text.isEmpty ? 'Не удалось выполнить запрос' : text;
}

class VacationCubit extends Cubit<VacationState> {
  VacationCubit({
    required VacationRepository repository,
    required VacationViewer viewer,
    DateTime Function()? now,
  }) : _repo = repository,
       super(_initial(viewer, (now ?? DateTime.now)()));

  final VacationRepository _repo;
  int _version = 0;

  static VacationState _initial(VacationViewer viewer, DateTime now) =>
      VacationState(viewer: viewer, today: vacationYmd(now), year: now.year);

  Future<void> start() => _loadAll(initial: true);

  Future<void> refresh() => _loadAll(initial: false);

  void selectTab(VacationTab tab) => emit(state.copyWith(tab: tab));

  Future<void> _loadAll({required bool initial}) async {
    final v = ++_version;
    emit(
      state.copyWith(
        load: initial || state.load != VacationLoad.ready
            ? VacationLoad.loading
            : null,
        refreshing: !initial && state.load == VacationLoad.ready,
        clearError: true,
      ),
    );
    final year = state.year;
    try {
      final results = await Future.wait<Object?>([
        _repo.fetchRequests(LeaveScope.mine),
        state.canDecide
            ? _repo
                  .fetchRequests(LeaveScope.toDecide)
                  .catchError((_) => const <LeaveRequest>[])
            : Future.value(const <LeaveRequest>[]),
        _repo.fetchKinds().catchError((_) => const <LeaveKind>[]),
        _repo.fetchBadge().catchError((_) => const LeaveBadge()),
        _balanceOrError(year),
        _absencesOrError(year),
      ]);
      if (v != _version || isClosed) return;
      final kinds = results[2] as List<LeaveKind>;
      final balance = results[4];
      final absences = results[5];
      emit(
        state.copyWith(
          load: VacationLoad.ready,
          refreshing: false,
          mine: sortLeaveRequests(results[0] as List<LeaveRequest>),
          inbox: sortLeaveRequests(results[1] as List<LeaveRequest>),
          kinds: kinds.isEmpty ? fallbackLeaveKinds : kinds,
          badge: results[3] as LeaveBadge,
          balance: balance is LeaveBalance ? balance : null,
          clearBalance: balance is! LeaveBalance,
          balanceError: balance is String ? balance : null,
          clearBalanceError: balance is! String,
          absences: absences is List<AbsenceDay> ? absences : const [],
          absenceError: absences is String ? absences : null,
          clearAbsenceError: absences is! String,
        ),
      );
    } catch (e) {
      if (v != _version || isClosed) return;
      emit(
        state.copyWith(
          load: state.load == VacationLoad.ready
              ? VacationLoad.ready
              : VacationLoad.failure,
          refreshing: false,
          error: _errorText(e),
          message: state.load == VacationLoad.ready ? _errorText(e) : null,
        ),
      );
    }
  }

  Future<Object> _balanceOrError(int year) => _repo
      .fetchBalance(year)
      .then<Object>((b) => b)
      .catchError((Object e) => _errorText(e));

  Future<Object> _absencesOrError(int year) => _repo
      .fetchAbsenceDays(year)
      .then<Object>((d) => d)
      .catchError((Object e) => _errorText(e));

  Future<void> changeYear(int year) async {
    if (year == state.year) return;
    final v = ++_version;
    emit(state.copyWith(year: year, refreshing: true, absences: const []));
    final res = await Future.wait([
      _balanceOrError(year),
      _absencesOrError(year),
    ]);
    if (v != _version || isClosed) return;
    final balance = res[0];
    final absences = res[1];
    emit(
      state.copyWith(
        refreshing: false,
        balance: balance is LeaveBalance ? balance : null,
        clearBalance: balance is! LeaveBalance,
        balanceError: balance is String ? balance : null,
        clearBalanceError: balance is! String,
        absences: absences is List<AbsenceDay> ? absences : const [],
        absenceError: absences is String ? absences : null,
        clearAbsenceError: absences is! String,
      ),
    );
  }

  Future<List<VacationPartner>> ensurePartners() async {
    if (state.partners.isNotEmpty) return state.partners;
    final list = await _repo.fetchPartners();
    if (!isClosed) emit(state.copyWith(partners: list));
    return list;
  }

  Future<LeaveBalance?> balanceFor(int year) async {
    if (state.balance?.year == year) return state.balance;
    try {
      return await _repo.fetchBalance(year);
    } catch (_) {
      return null;
    }
  }

  Future<String?> submit(LeaveRequestDraft draft) async {
    try {
      final created = await _repo.create(draft);
      if (isClosed) return null;
      emit(
        state.copyWith(
          mine: sortLeaveRequests([created, ...state.mine]),
          message: 'Заявка #${created.id} отправлена на согласование',
        ),
      );
      _reloadQuietly();
      return null;
    } catch (e) {
      return _errorText(e);
    }
  }

  Future<bool> approve(LeaveRequest r, {String? reason}) =>
      _act(r, () => _repo.approve(r.id, reason: reason), 'Заявка утверждена');

  Future<bool> decline(LeaveRequest r, {String? reason}) =>
      _act(r, () => _repo.decline(r.id, reason: reason), 'Заявка отклонена');

  Future<bool> withdraw(LeaveRequest r, {String? reason}) =>
      _act(r, () => _repo.withdraw(r.id, reason: reason), 'Заявка отозвана');

  Future<bool> cancel(LeaveRequest r, {String? reason}) =>
      _act(r, () => _repo.cancel(r.id, reason: reason), 'Отсутствие отменено');

  Future<bool> _act(
    LeaveRequest r,
    Future<LeaveRequest> Function() call,
    String done,
  ) async {
    if (state.busyIds.contains(r.id)) return false;
    emit(state.copyWith(busyIds: {...state.busyIds, r.id}));
    try {
      final updated = await call();
      if (isClosed) return true;
      List<LeaveRequest> swap(List<LeaveRequest> list) => [
        for (final x in list) x.id == updated.id ? updated : x,
      ];
      emit(
        state.copyWith(
          mine: swap(state.mine),
          inbox: swap(state.inbox),
          busyIds: {...state.busyIds}..remove(r.id),
          message: done,
        ),
      );
      _reloadQuietly();
      return true;
    } catch (e) {
      if (!isClosed) {
        emit(
          state.copyWith(
            busyIds: {...state.busyIds}..remove(r.id),
            message: _errorText(e),
          ),
        );
      }
      return false;
    }
  }

  void _reloadQuietly() {
    if (!isClosed) _loadAll(initial: false);
  }
}
