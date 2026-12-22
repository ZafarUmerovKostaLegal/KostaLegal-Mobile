import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../time_tracking/domain/entities/time_entry.dart';
import '../../domain/admin_logic.dart';
import '../../domain/admin_models.dart';
import '../../domain/admin_repository.dart';

class RatesSection extends Equatable {
  const RatesSection({
    this.rates = const [],
    this.costHidden = false,
    this.loading = true,
    this.error,
  });

  final List<UserRate> rates;
  final bool costHidden;
  final bool loading;
  final String? error;

  List<UserRate> of(RateKind kind) => [
    for (final rate in rates)
      if (rate.kind == kind) rate,
  ];

  @override
  List<Object?> get props => [rates, costHidden, loading, error];
}

class ProjectsSection extends Equatable {
  const ProjectsSection({
    this.catalog = const [],
    this.assignedIds = const [],
    this.partners = const [],
    this.canTransfer = false,
    this.loading = true,
    this.loaded = false,
    this.saving = false,
    this.error,
  });

  final List<AdminProject> catalog;
  final List<String> assignedIds;
  final List<AdminPartner> partners;
  final bool canTransfer;
  final bool loading;
  final bool loaded;
  final bool saving;
  final String? error;

  List<AdminProject> get assigned => assignedProjects(catalog, assignedIds);

  List<AdminProject> get available {
    final taken = assignedIds.toSet();
    return [
      for (final project in catalog)
        if (!taken.contains(project.id)) project,
    ];
  }

  String labelOf(String projectId) =>
      catalog.where((project) => project.id == projectId).firstOrNull?.label ??
      'Неизвестный проект';

  ProjectsSection copyWith({
    List<AdminProject>? catalog,
    List<String>? assignedIds,
    List<AdminPartner>? partners,
    bool? canTransfer,
    bool? loading,
    bool? loaded,
    bool? saving,
    String? Function()? error,
  }) => ProjectsSection(
    catalog: catalog ?? this.catalog,
    assignedIds: assignedIds ?? this.assignedIds,
    partners: partners ?? this.partners,
    canTransfer: canTransfer ?? this.canTransfer,
    loading: loading ?? this.loading,
    loaded: loaded ?? this.loaded,
    saving: saving ?? this.saving,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [
    catalog,
    assignedIds,
    partners,
    canTransfer,
    loading,
    loaded,
    saving,
    error,
  ];
}

class HoursSection extends Equatable {
  const HoursSection({
    required this.anchor,
    this.span = PeriodSpan.month,
    this.byProject = const {},
    this.loading = true,
    this.error,
  });

  final DateTime anchor;
  final PeriodSpan span;
  final Map<String, double> byProject;
  final bool loading;
  final String? error;

  (String, String) get range => periodRange(anchor, span);

  double get total => byProject.values.fold(0, (sum, hours) => sum + hours);

  @override
  List<Object?> get props => [anchor, span, byProject, loading, error];
}

class UserCardState extends Equatable {
  const UserCardState({
    required this.hours,
    this.user,
    this.loading = true,
    this.error,
    this.rates = const RatesSection(),
    this.projects = const ProjectsSection(),
  });

  final AdminUser? user;
  final bool loading;
  final String? error;
  final RatesSection rates;
  final ProjectsSection projects;
  final HoursSection hours;

  UserCardState copyWith({
    AdminUser? user,
    bool? loading,
    String? Function()? error,
    RatesSection? rates,
    ProjectsSection? projects,
    HoursSection? hours,
  }) => UserCardState(
    user: user ?? this.user,
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    rates: rates ?? this.rates,
    projects: projects ?? this.projects,
    hours: hours ?? this.hours,
  );

  @override
  List<Object?> get props => [user, loading, error, rates, projects, hours];
}

class UserCardCubit extends Cubit<UserCardState> {
  UserCardCubit({
    required AdminRepository repository,
    required this.access,
    required this.userId,
    DateTime Function() now = DateTime.now,
  }) : _repository = repository,
       _now = now,
       super(UserCardState(hours: HoursSection(anchor: now())));

  final AdminRepository _repository;
  final AdminAccess access;
  final int userId;
  final DateTime Function() _now;
  Future<void>? _synced;
  bool _ratesOpened = false;
  bool _projectsOpened = false;
  bool _hoursOpened = false;
  int _ratesRequest = 0;
  int _projectsRequest = 0;
  int _hoursRequest = 0;

  DateTime get today => _now();

  void _emit(UserCardState next) {
    if (!isClosed) emit(next);
  }

  Future<void> load() async {
    _emit(state.copyWith(loading: true, error: () => null));
    try {
      final user = await _repository.user(userId);
      _emit(state.copyWith(user: user, loading: false));
    } catch (e) {
      _emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<String?> _attempt(Future<void> Function(AdminUser user) action) async {
    final user = state.user;
    if (user == null) return 'Карточка ещё не загрузилась';
    try {
      await action(user);
      return null;
    } catch (e) {
      return userErrorText(e);
    }
  }

  Future<String?> saveInitials(String raw) => _attempt((user) async {
    final initials = normalizeInitials(raw);
    final problem = initialsProblem(initials);
    if (problem != null) throw ServerException(problem);
    final updated = await _repository.setInitials(user.id, initials);
    final current = state.user ?? user;
    _emit(state.copyWith(user: current.copyWith(initials: updated.initials)));
  });

  Future<String?> saveCapacity(double hours) => _attempt((user) async {
    await _repository.syncUser(user, weeklyCapacity: hours);
    final current = state.user ?? user;
    _emit(state.copyWith(user: current.copyWith(weeklyCapacity: hours)));
  });

  Future<String?> setManualArchived(bool archived) => _attempt((user) async {
    await _repository.setManualArchived(user, archived);
    final current = state.user ?? user;
    _emit(state.copyWith(user: current.copyWith(archived: archived)));
  });

  Future<void> _sync() async {
    final user = state.user;
    if (user == null || user.manual) return;
    final request = _synced ??= _repository.syncUser(user);
    try {
      await request;
    } catch (_) {
      _synced = null;
      rethrow;
    }
  }

  Future<void> openRates() async {
    if (_ratesOpened) return;
    _ratesOpened = true;
    await Future.wait([loadRates(), _openProjects()]);
  }

  Future<void> openProjects() async {
    final hours = _hoursOpened ? null : loadHours();
    _hoursOpened = true;
    await Future.wait([_openProjects(), ?hours]);
  }

  Future<void> _openProjects() async {
    if (_projectsOpened) return;
    _projectsOpened = true;
    await loadProjects();
  }

  Future<void> loadRates() async {
    final request = ++_ratesRequest;
    _emit(
      state.copyWith(
        rates: RatesSection(
          rates: state.rates.rates,
          costHidden: state.rates.costHidden,
        ),
      ),
    );
    try {
      await _sync();
      final (billable, cost) = await (
        _guard(_repository.billableRates(userId)),
        _guard(_repository.costRates(userId)),
      ).wait;
      final error = billable.error ?? cost.error;
      if (error != null) throw error;
      if (request != _ratesRequest) return;
      _emit(
        state.copyWith(
          rates: RatesSection(
            rates: [...?billable.value, ...?cost.value],
            costHidden: cost.value == null,
            loading: false,
          ),
        ),
      );
    } catch (e) {
      if (request != _ratesRequest) return;
      _emit(
        state.copyWith(
          rates: RatesSection(
            rates: state.rates.rates,
            costHidden: state.rates.costHidden,
            loading: false,
            error: userErrorText(e),
          ),
        ),
      );
    }
  }

  Future<({T? value, Object? error})> _guard<T>(Future<T> request) =>
      request.then(
        (value) => (value: value, error: null),
        onError: (Object error) => (value: null, error: error),
      );

  Future<String?> saveRate(
    RateDraft draft, {
    UserRate? editing,
    RateClosing? closing,
  }) async {
    final problem = rateProblem(
      state.rates.rates,
      draft,
      editingId: editing?.id,
      closingId: closing?.rate.id,
    );
    final startsNewPeriod =
        editing != null && rateStartsNewPeriod(editing, draft);
    if (problem != null && (!startsNewPeriod || draft.amount <= 0)) {
      return problem;
    }
    final error = await _attempt((user) async {
      if (editing == null) {
        await _createRate(draft, closing);
      } else if (startsNewPeriod) {
        final id = await _repository.changeRateFrom(
          user.id,
          draft,
          sourceRateId: editing.id,
        );
        if (id != null && draft.to != editing.to) {
          await _repository.setRateEnd(user.id, id, draft.to);
        }
      } else {
        await _repository.updateRate(user.id, editing.id, draft);
      }
    });
    await loadRates();
    return error;
  }

  Future<void> _createRate(RateDraft draft, RateClosing? closing) async {
    if (closing != null) {
      await _repository.setRateEnd(userId, closing.rate.id, closing.to);
    }
    try {
      await _repository.createRate(userId, draft);
    } catch (_) {
      if (closing != null) {
        await _guard(
          _repository.setRateEnd(userId, closing.rate.id, closing.rate.to),
        );
      }
      rethrow;
    }
  }

  Future<String?> changeRateFrom(
    UserRate rate, {
    required String from,
    required double amount,
  }) async {
    if (amount <= 0) return 'Введите сумму больше нуля';
    final error = await _attempt(
      (user) => _repository.changeRateFrom(
        user.id,
        RateDraft(
          kind: rate.kind,
          amount: amount,
          currency: rate.currency,
          from: from,
          projectId: rate.projectId,
        ),
        sourceRateId: rate.id,
      ),
    );
    if (error == null) await loadRates();
    return error;
  }

  Future<String?> deleteRate(UserRate rate) async {
    final error = await _attempt(
      (user) => _repository.deleteRate(user.id, rate.id),
    );
    if (error == null) await loadRates();
    return error;
  }

  Future<void> loadProjects() async {
    final request = ++_projectsRequest;
    _emit(
      state.copyWith(
        projects: state.projects.copyWith(loading: true, error: () => null),
      ),
    );
    try {
      await _sync();
      final (catalog, assigned, transfer, partners) = await (
        _guard(_repository.projects()),
        _guard(_repository.projectAccess(userId)),
        _guard(_repository.canTransferWithoutAccess(userId)),
        _guard(
          access.canManageProjects
              ? _repository.partners()
              : Future.value(const <AdminPartner>[]),
        ),
      ).wait;
      final error = catalog.error ?? assigned.error;
      if (error != null) throw error;
      if (request != _projectsRequest) return;
      _emit(
        state.copyWith(
          projects: ProjectsSection(
            catalog: catalog.value ?? const [],
            assignedIds: assigned.value ?? const [],
            canTransfer: transfer.value ?? false,
            partners: partners.value ?? const [],
            loading: false,
            loaded: true,
          ),
        ),
      );
    } catch (e) {
      if (request != _projectsRequest) return;
      _emit(
        state.copyWith(
          projects: state.projects.copyWith(
            loading: false,
            error: () => userErrorText(e),
          ),
        ),
      );
    }
  }

  Future<String?> setProjectAccess(List<String> projectIds) async {
    if (!access.canManageProjects) return 'Недостаточно прав для изменений';
    if (!state.projects.loaded) return 'Проекты ещё не загрузились';
    if (state.projects.saving) return 'Предыдущее изменение сохраняется';
    final before = state.projects.assignedIds;
    _emit(state.copyWith(projects: state.projects.copyWith(saving: true)));
    final error = await _attempt(
      (user) => _repository.setProjectAccess(user.id, projectIds),
    );
    var actual = projectIds;
    if (error != null) {
      actual =
          (await _guard(_repository.projectAccess(userId))).value ?? before;
    }
    _emit(
      state.copyWith(
        projects: state.projects.copyWith(assignedIds: actual, saving: false),
      ),
    );
    return error;
  }

  Future<String?> addProjects(Iterable<String> ids) =>
      setProjectAccess({...state.projects.assignedIds, ...ids}.toList());

  Future<String?> removeProject(String id) => setProjectAccess([
    for (final assigned in state.projects.assignedIds)
      if (assigned != id) assigned,
  ]);

  Future<String?> setTransferWithoutAccess(bool enabled) async {
    if (state.projects.saving) return 'Предыдущее изменение сохраняется';
    _emit(
      state.copyWith(
        projects: state.projects.copyWith(canTransfer: enabled, saving: true),
      ),
    );
    final error = await _attempt(
      (user) => _repository.setTransferWithoutAccess(user.id, enabled),
    );
    _emit(
      state.copyWith(
        projects: state.projects.copyWith(
          canTransfer: error == null ? enabled : !enabled,
          saving: false,
        ),
      ),
    );
    return error;
  }

  Future<void> showPeriod(PeriodSpan span) => _showHours(_now(), span);

  Future<void> movePeriod(int step) => _showHours(
    shiftPeriod(state.hours.anchor, state.hours.span, step),
    state.hours.span,
  );

  Future<void> loadHours() => _showHours(state.hours.anchor, state.hours.span);

  Future<void> _showHours(DateTime anchor, PeriodSpan span) async {
    final request = ++_hoursRequest;
    final (from, to) = periodRange(anchor, span);
    _emit(
      state.copyWith(
        hours: HoursSection(
          anchor: anchor,
          span: span,
          byProject: state.hours.range == (from, to)
              ? state.hours.byProject
              : const {},
        ),
      ),
    );
    final result = await _guard(_repository.projectHours(userId, from, to));
    if (request != _hoursRequest) return;
    final error = result.error;
    _emit(
      state.copyWith(
        hours: HoursSection(
          anchor: anchor,
          span: span,
          byProject: result.value ?? const {},
          loading: false,
          error: error == null ? null : userErrorText(error),
        ),
      ),
    );
  }

  Future<List<TimeEntry>> projectEntries(String projectId) {
    final (from, to) = state.hours.range;
    return _repository.projectEntries(userId, projectId, from, to);
  }
}
