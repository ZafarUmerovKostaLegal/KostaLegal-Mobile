import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../admin/domain/admin_logic.dart';
import '../../../admin/domain/admin_models.dart';
import '../../../contacts/domain/contacts_models.dart';
import '../../domain/entities/tt_projects.dart';
import '../../domain/repositories/tt_projects_repository.dart';
import '../../domain/tt_projects_logic.dart';
import '../projects_env.dart';

class MemberEntry extends Equatable {
  const MemberEntry({
    required this.id,
    required this.name,
    this.position = '',
    this.email = '',
    this.active = true,
    this.rates,
    this.ratesError,
    this.typed,
    this.from,
  });

  final int id;
  final String name;
  final String position;
  final String email;
  final bool active;
  final List<UserRate>? rates;
  final String? ratesError;
  final double? typed;
  final String? from;

  MemberEntry copyWith({
    List<UserRate>? rates,
    String? Function()? ratesError,
    double? Function()? typed,
    String? Function()? from,
  }) => MemberEntry(
    id: id,
    name: name,
    position: position,
    email: email,
    active: active,
    rates: rates ?? this.rates,
    ratesError: ratesError == null ? this.ratesError : ratesError(),
    typed: typed == null ? this.typed : typed(),
    from: from == null ? this.from : from(),
  );

  @override
  List<Object?> get props => [
    id,
    name,
    position,
    email,
    active,
    rates,
    ratesError,
    typed,
    from,
  ];
}

class TtProjectFormState extends Equatable {
  const TtProjectFormState({
    this.loading = true,
    this.error,
    this.clients = const [],
    this.projects = const [],
    this.people = const [],
    this.clientId,
    this.project,
    this.form = const ProjectForm(),
    this.members = const [],
    this.savedIds = const {},
    this.membersError,
    this.tasks = defaultProjectTasks,
    this.flat = true,
    this.savedFlat,
    this.saving = false,
    this.problem,
  });

  final bool loading;
  final String? error;
  final List<ClientInfo> clients;
  final List<ProjectInfo> projects;
  final List<Colleague> people;
  final String? clientId;
  final ProjectInfo? project;
  final ProjectForm form;
  final List<MemberEntry> members;
  final Set<int> savedIds;
  final String? membersError;
  final List<String> tasks;
  final bool flat;
  final bool? savedFlat;
  final bool saving;
  final String? problem;

  bool get creating => project == null;
  bool get hasPartner =>
      members.any((member) => isPartnerPosition(member.position));
  bool get showsFlat =>
      creating ? tasks.contains(registrationTask) : savedFlat != null;

  ClientInfo? get client {
    for (final client in clients) {
      if (client.id == clientId) return client;
    }
    return null;
  }

  TtProjectFormState copyWith({
    bool? loading,
    String? Function()? error,
    List<ClientInfo>? clients,
    List<ProjectInfo>? projects,
    List<Colleague>? people,
    String? clientId,
    ProjectInfo? project,
    ProjectForm? form,
    List<MemberEntry>? members,
    Set<int>? savedIds,
    String? Function()? membersError,
    List<String>? tasks,
    bool? flat,
    bool? Function()? savedFlat,
    bool? saving,
    String? Function()? problem,
  }) => TtProjectFormState(
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
    clients: clients ?? this.clients,
    projects: projects ?? this.projects,
    people: people ?? this.people,
    clientId: clientId ?? this.clientId,
    project: project ?? this.project,
    form: form ?? this.form,
    members: members ?? this.members,
    savedIds: savedIds ?? this.savedIds,
    membersError: membersError == null ? this.membersError : membersError(),
    tasks: tasks ?? this.tasks,
    flat: flat ?? this.flat,
    savedFlat: savedFlat == null ? this.savedFlat : savedFlat(),
    saving: saving ?? this.saving,
    problem: problem == null ? this.problem : problem(),
  );

  @override
  List<Object?> get props => [
    loading,
    error,
    clients,
    projects,
    people,
    clientId,
    project,
    form,
    members,
    savedIds,
    membersError,
    tasks,
    flat,
    savedFlat,
    saving,
    problem,
  ];
}

class TtProjectFormCubit extends Cubit<TtProjectFormState> {
  TtProjectFormCubit(this._env, {ProjectInfo? project, String? clientId})
    : super(
        TtProjectFormState(
          project: project,
          clientId: project?.clientId ?? clientId,
          form: project == null ? const ProjectForm() : formOfProject(project),
        ),
      );

  final ProjectsEnv _env;

  TtProjectsRepository get _repository => _env.repository;

  String get today => toIsoDay(_env.now());

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: () => null));
    try {
      if (state.creating) {
        final loading = (_repository.clients(), _repository.projects());
        await Future.wait<Object?>([loading.$1, loading.$2]);
        final clients = await loading.$1;
        final projects = await loading.$2;
        if (isClosed) return;
        emit(
          state.copyWith(
            clients: clients,
            projects: projects,
            form: state.form.copyWith(
              currency: _currencyOf(clients, state.clientId),
            ),
          ),
        );
      } else {
        await Future.wait([loadMembers(), _loadFlat(state.project!)]);
      }
      final people = await _people();
      if (isClosed) return;
      emit(state.copyWith(loading: false, people: people));
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  Future<List<Colleague>> _people() async {
    try {
      return await _env.contacts.colleagues();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _loadFlat(ProjectInfo project) async {
    bool? flat;
    try {
      flat = await _repository.flatRegistration(project);
    } catch (_) {
      flat = null;
    }
    if (isClosed) return;
    emit(state.copyWith(savedFlat: () => flat, flat: flat ?? true));
  }

  Future<void> loadMembers() async {
    final project = state.project;
    if (project == null) return;
    try {
      final members = await _repository.members(project.id);
      if (isClosed) return;
      emit(
        state.copyWith(
          membersError: () => null,
          savedIds: {for (final member in members) member.id},
          members: [
            for (final member in members)
              MemberEntry(
                id: member.id,
                name: member.name,
                position: member.position,
                active: member.active,
              ),
          ],
        ),
      );
      unawaited(_loadMissingRates());
    } catch (e) {
      if (isClosed) return;
      emit(state.copyWith(membersError: () => userErrorText(e)));
    }
  }

  Future<void> _loadMissingRates() async {
    if (!state.form.personalRates) return;
    final ids = [
      for (final member in state.members)
        if (member.rates == null && member.ratesError == null) member.id,
    ];
    const parallel = 6;
    for (var start = 0; start < ids.length; start += parallel) {
      await Future.wait(ids.skip(start).take(parallel).map(loadRates));
      if (isClosed) return;
    }
  }

  Future<void> loadRates(int userId) async {
    try {
      final rates = await _env.admin.billableRates(userId);
      _update(
        userId,
        (member) => member.copyWith(rates: rates, ratesError: () => null),
      );
    } catch (e) {
      final text = userErrorText(e);
      _update(userId, (member) => member.copyWith(ratesError: () => text));
    }
  }

  void _update(int id, MemberEntry Function(MemberEntry member) change) {
    if (isClosed) return;
    emit(
      state.copyWith(
        members: [
          for (final member in state.members)
            member.id == id ? change(member) : member,
        ],
      ),
    );
  }

  String? _currencyOf(List<ClientInfo> clients, String? id) {
    for (final client in clients) {
      if (client.id == id && rateCurrencies.contains(client.details.currency)) {
        return client.details.currency;
      }
    }
    return null;
  }

  void selectClient(ClientInfo client) => emit(
    state.copyWith(
      clientId: client.id,
      problem: () => null,
      form: state.form.copyWith(
        currency: _currencyOf([client], client.id),
        code: '',
      ),
    ),
  );

  Future<String?> addClient(ClientDraft draft) async {
    try {
      final client = await _repository.createClient(draft);
      if (isClosed) return null;
      emit(state.copyWith(clients: [...state.clients, client]));
      selectClient(client);
      return null;
    } catch (e) {
      return userErrorText(e);
    }
  }

  void edit(ProjectForm form) {
    final hadRates = state.form.personalRates;
    emit(state.copyWith(form: form, problem: () => null));
    if (!hadRates && form.personalRates) unawaited(_loadMissingRates());
  }

  String? suggestedCode(String name) {
    final client = state.client;
    return client == null
        ? null
        : suggestProjectCode(
            name: name,
            client: client,
            clients: state.clients,
            projects: state.projects,
          );
  }

  Future<void> addMembers(List<Colleague> people) async {
    emit(
      state.copyWith(
        problem: () => null,
        members: [
          ...state.members,
          for (final person in people)
            MemberEntry(
              id: person.id,
              name: person.name.isEmpty ? person.email : person.name,
              email: person.email,
              position: person.position,
            ),
        ],
      ),
    );
    await _loadMissingRates();
  }

  void removeMember(int id) => emit(
    state.copyWith(
      problem: () => null,
      members: [
        for (final member in state.members)
          if (member.id != id) member,
      ],
    ),
  );

  void setRate(int id, double? amount, String? from) => _update(
    id,
    (member) => member.copyWith(typed: () => amount, from: () => from),
  );

  void setTasks(Set<String> selected) => emit(
    state.copyWith(
      tasks: [
        for (final task in defaultProjectTasks)
          if (selected.contains(task)) task,
      ],
    ),
  );

  void setFlat(bool flat) => emit(state.copyWith(flat: flat));

  MemberRate? rateOf(MemberEntry member) => _pickRate(member.rates ?? const []);

  MemberRate? _pickRate(List<UserRate> rates) =>
      memberRate(rates, state.project?.id ?? '', state.form.currency, today);

  double? savedAmount(MemberEntry member) {
    final rate = rateOf(member)?.rate;
    return rate == null || rate.currency != state.form.currency
        ? null
        : rate.amount;
  }

  double? amountOf(MemberEntry member) => member.typed ?? savedAmount(member);

  double? _changedAmount(MemberEntry member) {
    final typed = member.typed;
    return typed == null || typed == savedAmount(member) ? null : typed;
  }

  String? _problem() {
    if (state.clientId == null) return 'Выберите клиента';
    final problem = projectFormProblem(state.form);
    if (problem != null || !state.form.personalRates) return problem;
    for (final member in state.members) {
      if (!state.savedIds.contains(member.id) && (amountOf(member) ?? 0) <= 0) {
        return 'Укажите ставку: ${member.name}';
      }
    }
    return null;
  }

  Future<(ProjectInfo?, String?)> save() async {
    if (state.saving) return (null, null);
    final problem = _problem();
    emit(state.copyWith(problem: () => problem, saving: problem == null));
    if (problem != null) return (null, problem);
    try {
      return await (state.creating ? _create() : _saveChanges());
    } catch (e) {
      final text = userErrorText(e);
      if (!isClosed) emit(state.copyWith(problem: () => text));
      return (null, text);
    } finally {
      if (!isClosed) emit(state.copyWith(saving: false));
    }
  }

  Future<(ProjectInfo?, String?)> _create() async {
    final project = await _repository.createProject(
      state.clientId!,
      state.form,
      members: [
        for (final member in state.members)
          NewProjectMember(
            member.id,
            state.form.personalRates ? amountOf(member) : null,
          ),
      ],
      tasks: state.tasks,
    );
    if (!state.showsFlat || state.flat) return (project, null);
    try {
      await _repository.setFlatRegistration(project, false);
      return (project, null);
    } catch (e) {
      return (
        project,
        'Проект создан, но оплата «$registrationTask» осталась '
            'фиксированной: ${userErrorText(e)}',
      );
    }
  }

  Future<(ProjectInfo?, String?)> _saveChanges() async {
    final project = await _repository.updateProject(state.project!, state.form);
    emit(state.copyWith(project: project));
    final failures = <String>[];
    Future<void> step(String name, Future<void> Function() action) async {
      try {
        await action();
      } catch (e) {
        failures.add('$name: ${userErrorText(e)}');
      }
    }

    final savedFlat = state.savedFlat;
    if (savedFlat != null && savedFlat != state.flat) {
      await step(registrationTask, () async {
        await _repository.setFlatRegistration(project, state.flat);
        emit(state.copyWith(savedFlat: () => state.flat));
      });
    }
    if (state.membersError == null) {
      final added = [
        for (final member in state.members)
          if (!state.savedIds.contains(member.id)) member,
      ];
      if (added.isNotEmpty) await step('Сотрудники', () => _sync(added));
      for (final member in state.members) {
        await step(member.name, () => _saveMember(project, member));
      }
      final kept = {for (final member in state.members) member.id};
      for (final id in state.savedIds.difference(kept)) {
        await step('Удаление сотрудника', () async {
          await _repository.removeMember(project.id, id);
          emit(state.copyWith(savedIds: {...state.savedIds}..remove(id)));
        });
      }
    }
    if (failures.isEmpty) return (project, null);
    final text = 'Проект сохранён, но не всё удалось:\n${failures.join('\n')}';
    if (!isClosed) emit(state.copyWith(problem: () => text));
    return (null, text);
  }

  Future<void> _sync(List<MemberEntry> added) async {
    final known = {
      for (final user in await _env.settings.listOrgUsers()) user.authUserId,
    };
    for (final member in added) {
      if (!known.contains(member.id)) {
        await _env.admin.syncUser(
          AdminUser(
            id: member.id,
            name: member.name,
            email: member.email,
            position: member.position,
          ),
        );
      }
    }
  }

  Future<void> _saveMember(ProjectInfo project, MemberEntry member) async {
    final isNew = !state.savedIds.contains(member.id);
    final amount = state.form.personalRates ? _changedAmount(member) : null;
    if (!isNew && amount == null) return;
    if (amount == null) {
      await _repository.addMember(project.id, member.id);
    } else {
      await _saveRate(project, member, amount, isNew: isNew);
    }
    emit(state.copyWith(savedIds: {...state.savedIds, member.id}));
    if (amount != null) {
      _update(
        member.id,
        (saved) => saved.copyWith(typed: () => null, from: () => null),
      );
      await loadRates(member.id);
    }
  }

  Future<void> _saveRate(
    ProjectInfo project,
    MemberEntry member,
    double amount, {
    required bool isNew,
  }) async {
    final currency = state.form.currency;
    final rates = await _env.admin.billableRates(member.id);
    RateDraft draft(String? from) => RateDraft(
      kind: RateKind.billable,
      amount: amount,
      currency: currency,
      from: from,
      projectId: project.id,
    );
    if (!isNew && member.from != null) {
      final rate = _pickRate(rates);
      await _env.admin.changeRateFrom(
        member.id,
        draft(member.from),
        sourceRateId: rate?.source == RateSource.project ? rate!.rate.id : null,
      );
      return;
    }
    if (!hasCurrentRate(rates, currency, today)) {
      await _env.admin.createRate(member.id, draft(null));
      if (isNew) await _repository.addMember(project.id, member.id);
      return;
    }
    await _repository.addMember(project.id, member.id, rate: amount);
  }
}
