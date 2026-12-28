import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../attendance/domain/repositories/attendance_markers_repository.dart';
import '../../domain/entities/vacation_models.dart';
import '../../domain/entities/vacation_schedule_models.dart';
import '../../domain/repositories/vacation_repository.dart';
import '../../domain/repositories/vacation_schedule_repository.dart';
import '../../domain/utils/vacation_access.dart';
import '../../domain/utils/vacation_attendance.dart';
import '../../domain/utils/vacation_logic.dart';
import 'team_overlap.dart';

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
    this.all,
    this.allError,
    this.badge = const LeaveBadge(),
    this.absences = const [],
    this.absenceError,
    this.lates = const [],
    this.latesError,
    this.latesHidden = false,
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
  final List<LeaveRequest>? all;
  final String? allError;
  final LeaveBadge badge;
  final List<AbsenceDay> absences;
  final String? absenceError;
  final List<LateMark> lates;
  final String? latesError;
  final bool latesHidden;
  final List<VacationPartner> partners;
  final Set<int> busyIds;
  final String? error;
  final String? message;
  final int messageId;

  List<LateMark> get shownLates => latesHidden ? const [] : lates;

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

  List<LeaveRequest> get own =>
      mine.where((r) => isOwnLeave(r, viewer)).toList();

  int get minePending => own.where(isAwaitingDecision).length;

  LeaveRequest? request(int id) =>
      [...mine, ...inbox, ...?all].where((r) => r.id == id).firstOrNull;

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
    List<LeaveRequest>? all,
    String? Function()? allError,
    LeaveBadge? badge,
    List<AbsenceDay>? absences,
    String? absenceError,
    bool clearAbsenceError = false,
    List<LateMark>? lates,
    String? Function()? latesError,
    bool? latesHidden,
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
      all: all ?? this.all,
      allError: allError == null ? this.allError : allError(),
      badge: badge ?? this.badge,
      absences: absences ?? this.absences,
      absenceError: clearAbsenceError
          ? null
          : absenceError ?? this.absenceError,
      lates: lates ?? this.lates,
      latesError: latesError == null ? this.latesError : latesError(),
      latesHidden: latesHidden ?? this.latesHidden,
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
    all,
    allError,
    badge,
    absences,
    absenceError,
    lates,
    latesError,
    latesHidden,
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
    required VacationScheduleRepository schedule,
    required AttendanceMarkersRepository attendance,
    required VacationViewer viewer,
    VacationTab? tab,
    DateTime Function()? now,
  }) : _repo = repository,
       _schedule = schedule,
       _attendance = attendance,
       _overlap = TeamOverlap(repository, schedule),
       super(_initial(viewer, (now ?? DateTime.now)()).copyWith(tab: tab));

  final VacationRepository _repo;
  final VacationScheduleRepository _schedule;
  final AttendanceMarkersRepository _attendance;
  final TeamOverlap _overlap;
  int _version = 0;
  int _latesRequest = 0;
  int? _latesYear;

  static VacationState _initial(VacationViewer viewer, DateTime now) =>
      VacationState(viewer: viewer, today: vacationYmd(now), year: now.year);

  Future<void> start() => _loadAll(initial: true);

  Future<void> refresh() async {
    if (_latesYear != null) _loadLates();
    await _loadAll(initial: false);
  }

  Future<void> showLates() async {
    if (_latesYear != state.year) await _loadLates();
  }

  void toggleLates() => emit(state.copyWith(latesHidden: !state.latesHidden));

  Future<void> _loadLates() async {
    if (!canManageSchedule(state.viewer)) return;
    final request = ++_latesRequest;
    final year = _latesYear = state.year;
    final (from, end) = ('$year-01-01', '$year-12-31');
    emit(state.copyWith(latesError: () => null));
    if (from.compareTo(state.today) > 0) return;
    try {
      final markers = await _attendance.markers(
        dateFrom: from,
        dateTo: end.compareTo(state.today) > 0 ? state.today : end,
      );
      final people = await _schedule.people(year);
      final hidden = await _schedule.hidden().catchError(
        (_) => const RosterHidden(),
      );
      final partners = await ensurePartners();
      if (isClosed || request != _latesRequest) return;
      emit(
        state.copyWith(
          lates: lateMarks(
            markers,
            year: year,
            people: people,
            hidden: hidden,
            partnerIds: {for (final partner in partners) partner.userId},
          ),
        ),
      );
    } catch (error) {
      if (isClosed || request != _latesRequest) return;
      emit(state.copyWith(latesError: () => userErrorText(error)));
    }
  }

  void selectTab(VacationTab tab) => emit(state.copyWith(tab: tab));

  Future<void> _loadAll({required bool initial}) async {
    final v = ++_version;
    _overlap.clear();
    if (state.all != null) loadAll();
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

  Future<void> loadAll() async {
    if (!state.canDecide) return;
    emit(state.copyWith(allError: () => null));
    try {
      final all = await _repo.fetchRequests(LeaveScope.all);
      if (!isClosed) emit(state.copyWith(all: sortLeaveRequests(all)));
    } catch (e) {
      if (!isClosed) emit(state.copyWith(allError: () => _errorText(e)));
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
    emit(
      state.copyWith(
        year: year,
        refreshing: true,
        absences: const [],
        lates: const [],
      ),
    );
    if (_latesYear != null) _loadLates();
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

  Future<List<StaffOption>> staff() => _schedule.staff(
    vacationParseYmd(state.today).year,
    withAccounts: canFileForAny(state.viewer),
    selfId: state.viewer.id,
  );

  Future<String?> overlapWarning(String from, String to, {int? employeeId}) =>
      _overlap.warning(
        userId: employeeId ?? state.viewer.id,
        own: employeeId == null,
        from: from,
        to: to,
      );

  Future<LeaveBalance?> balanceFor(int year, {int? employeeId}) async {
    if (employeeId == null && state.balance?.year == year) return state.balance;
    try {
      return await _repo.fetchBalance(year, employeeUserId: employeeId);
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
          message: draft.employeeName == null
              ? 'Заявка #${created.id} отправлена на согласование'
              : 'Заявка #${created.id} за сотрудника ${draft.employeeName} '
                    'отправлена на согласование',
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

  Future<Uint8List> application(LeaveRequest r) => _repo.application(r.id);

  Future<bool> delete(LeaveRequest r) async {
    if (state.busyIds.contains(r.id)) return false;
    emit(state.copyWith(busyIds: {...state.busyIds, r.id}));
    try {
      await _repo.delete(r.id);
      if (isClosed) return true;
      List<LeaveRequest> drop(List<LeaveRequest> list) => [
        for (final x in list)
          if (x.id != r.id) x,
      ];
      emit(
        state.copyWith(
          mine: drop(state.mine),
          inbox: drop(state.inbox),
          all: state.all == null ? null : drop(state.all!),
          busyIds: {...state.busyIds}..remove(r.id),
          message: 'Заявка #${r.id} удалена',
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
          all: state.all == null ? null : swap(state.all!),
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
