import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/security_logic.dart';
import '../../domain/security_models.dart';
import '../../domain/security_repository.dart';

class SecurityPart<T> extends Equatable {
  const SecurityPart({this.data, this.loading = false, this.error});

  final T? data;
  final bool loading;
  final String? error;

  @override
  List<Object?> get props => [data, loading, error];
}

class SecurityState extends Equatable {
  const SecurityState({
    this.events = const SecurityPart(loading: true),
    this.storage = const SecurityPart(),
    this.limits = const SecurityPart(),
    this.filter = const GuardFilter(),
  });

  final SecurityPart<List<GuardEvent>> events;
  final SecurityPart<GuardStorage> storage;
  final SecurityPart<List<GuardLimit>> limits;
  final GuardFilter filter;

  List<GuardEvent> get journal => events.data ?? const [];

  List<GuardUser> get users => {
    ...guardUsers(journal),
    for (final file in storage.data?.files ?? const <StoredFile>[])
      ...file.users.isEmpty ? [file.user] : file.users,
  }.toList();

  GuardUser? get user => guardUser(users, filter.userId);

  SecurityState copyWith({
    SecurityPart<List<GuardEvent>>? events,
    SecurityPart<GuardStorage>? storage,
    SecurityPart<List<GuardLimit>>? limits,
    GuardFilter? filter,
  }) => SecurityState(
    events: events ?? this.events,
    storage: storage ?? this.storage,
    limits: limits ?? this.limits,
    filter: filter ?? this.filter,
  );

  @override
  List<Object?> get props => [events, storage, limits, filter];
}

class SecurityCubit extends Cubit<SecurityState> {
  SecurityCubit({
    required SecurityRepository repository,
    required SecurityUserStore userStore,
  }) : _repository = repository,
       _userStore = userStore,
       super(SecurityState(filter: GuardFilter(userId: userStore.read())));

  final SecurityRepository _repository;
  final SecurityUserStore _userStore;
  int _eventsRequest = 0;
  int _storageRequest = 0;
  int _limitsRequest = 0;

  Future<void> load() => Future.wait([loadEvents(), loadLimits()]);

  Future<void> loadEvents({bool quiet = false}) async {
    final request = ++_eventsRequest;
    final before = state.events;
    if (!quiet) {
      emit(
        state.copyWith(events: SecurityPart(data: before.data, loading: true)),
      );
    }
    SecurityPart<List<GuardEvent>> next;
    try {
      next = SecurityPart(data: await _repository.events());
    } catch (e) {
      next = SecurityPart(data: state.events.data, error: userErrorText(e));
    }
    if (isClosed || request != _eventsRequest) return;
    final events = next.data;
    final lost =
        before.data == null &&
        events != null &&
        guardUser(guardUsers(events), state.filter.userId) == null;
    emit(
      state.copyWith(
        events: next,
        filter: lost ? state.filter.withUser(null) : null,
      ),
    );
  }

  Future<void> loadStorage() async {
    final request = ++_storageRequest;
    emit(
      state.copyWith(
        storage: SecurityPart(data: state.storage.data, loading: true),
      ),
    );
    SecurityPart<GuardStorage> next;
    try {
      next = SecurityPart(data: await _repository.storage());
    } catch (e) {
      next = SecurityPart(data: state.storage.data, error: userErrorText(e));
    }
    if (isClosed || request != _storageRequest) return;
    emit(state.copyWith(storage: next));
  }

  Future<void> loadLimits() async {
    final request = ++_limitsRequest;
    emit(
      state.copyWith(
        limits: SecurityPart(data: state.limits.data, loading: true),
      ),
    );
    SecurityPart<List<GuardLimit>> next;
    try {
      next = SecurityPart(data: await _repository.limits());
    } catch (e) {
      next = SecurityPart(data: state.limits.data, error: userErrorText(e));
    }
    if (isClosed || request != _limitsRequest) return;
    emit(state.copyWith(limits: next));
  }

  void search(String query) =>
      emit(state.copyWith(filter: state.filter.withQuery(query)));

  void apply(GuardFilter filter) {
    final changed = filter.userId != state.filter.userId;
    emit(state.copyWith(filter: filter));
    if (changed) _userStore.write(filter.userId);
  }

  Future<String?> saveLimit(GuardUser? user, int? megabytes) async {
    try {
      await _repository.saveLimit(GuardLimit.of(user, megabytes));
    } catch (e) {
      return userErrorText(e);
    }
    if (isClosed) return null;
    _limitsRequest++;
    emit(
      state.copyWith(
        limits: SecurityPart(
          data: [
            for (final limit in state.limits.data ?? const <GuardLimit>[])
              if (!limit.matches(user)) limit,
            if (megabytes != null) GuardLimit.of(user, megabytes),
          ],
        ),
      ),
    );
    return null;
  }

  Future<String?> deleteFiles(List<StoredFile> files) async {
    String? error;
    try {
      await _repository.deleteFiles([for (final file in files) file.id]);
    } catch (e) {
      error = userErrorText(e);
    }
    if (isClosed) return error;
    await Future.wait([loadStorage(), loadEvents(quiet: true)]);
    return error;
  }
}
