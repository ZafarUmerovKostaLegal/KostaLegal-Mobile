import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/entities/tt_duplicates.dart';
import '../../domain/repositories/tt_projects_repository.dart';
import '../../domain/tt_duplicates_logic.dart';
import '../../domain/tt_invoice_logic.dart';
import 'tt_project_cubit.dart';

class TtDuplicatesState extends Equatable {
  const TtDuplicatesState({
    required this.period,
    this.loading = true,
    this.busy = false,
    this.error,
    this.groups = const [],
    this.archived = const [],
    this.picked = const {},
    this.message,
    this.messageId = 0,
  });

  final ProjectPeriod period;
  final bool loading;
  final bool busy;
  final String? error;
  final List<DuplicateGroup> groups;
  final List<ArchivedEntry> archived;
  final Set<String> picked;
  final String? message;
  final int messageId;

  int get entryCount => groups.fold(0, (sum, g) => sum + g.entries.length);

  int get userCount => {
    for (final group in groups)
      for (final entry in group.entries) entry.userId,
  }.length;

  TtDuplicatesState copyWith({
    ProjectPeriod? period,
    bool? loading,
    bool? busy,
    String? Function()? error,
    List<DuplicateGroup>? groups,
    List<ArchivedEntry>? archived,
    Set<String>? picked,
    String? message,
  }) => TtDuplicatesState(
    period: period ?? this.period,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    error: error == null ? this.error : error(),
    groups: groups ?? this.groups,
    archived: archived ?? this.archived,
    picked: picked ?? this.picked,
    message: message ?? this.message,
    messageId: message == null ? messageId : messageId + 1,
  );

  @override
  List<Object?> get props => [
    period,
    loading,
    busy,
    error,
    groups,
    archived,
    picked,
    messageId,
  ];
}

class TtDuplicatesCubit extends Cubit<TtDuplicatesState> {
  TtDuplicatesCubit(this._repository, this._project, ProjectPeriod period)
    : super(TtDuplicatesState(period: period));

  final TtProjectsRepository _repository;
  final ProjectRef _project;
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    emit(state.copyWith(loading: true, error: () => null));
    try {
      final (found, archived) = await ttBoth(
        _repository.duplicates(
          _project,
          from: state.period.from,
          to: state.period.to,
        ),
        _repository.archivedEntries(_project),
      );
      if (isClosed || request != _request) return;
      final groups = splitDuplicatesByDay(found);
      emit(
        state.copyWith(
          loading: false,
          groups: groups,
          archived: archived,
          picked: repeatedKeys(groups),
        ),
      );
    } catch (e) {
      if (isClosed || request != _request) return;
      emit(
        state.copyWith(
          loading: false,
          groups: const [],
          picked: const {},
          error: () => userErrorText(e),
        ),
      );
    }
  }

  Future<void> setPeriod(ProjectPeriod period) {
    emit(state.copyWith(period: period, groups: const [], picked: const {}));
    return load();
  }

  void toggle(DuplicateGroup group, DuplicateEntry entry) {
    if (state.busy) return;
    final key = entry.key;
    if (state.picked.contains(key)) {
      emit(state.copyWith(picked: {...state.picked}..remove(key)));
    } else if (canArchiveMore(group, state.picked, entry)) {
      emit(state.copyWith(picked: {...state.picked, key}));
    } else {
      emit(state.copyWith(message: 'В группе должна остаться одна запись'));
    }
  }

  void pickRepeats() =>
      emit(state.copyWith(picked: repeatedKeys(state.groups)));

  void clearPicked() => emit(state.copyWith(picked: const {}));

  Future<void> archive() => _run(() async {
    final result = await _repository.archiveDuplicates(_project, [
      for (final group in state.groups)
        for (final entry in group.entries)
          if (state.picked.contains(entry.key)) (group, entry),
    ]);
    final invoiced = result.skipped.where((r) => r == 'on_invoice').length;
    final other = result.skipped.length - invoiced;
    return [
      'В архиве: ${result.archived}.',
      if (invoiced > 0) 'Уже в счетах, не тронуты: $invoiced.',
      if (other > 0) 'Пропущено: $other.',
    ].join(' ');
  }, enabled: state.picked.isNotEmpty);

  Future<void> restore(ArchivedEntry entry) => _run(() async {
    await _repository.restoreEntry(_project, entry.id);
    return 'Запись восстановлена';
  });

  Future<void> _run(
    Future<String> Function() action, {
    bool enabled = true,
  }) async {
    if (state.busy || state.loading || !enabled) return;
    emit(state.copyWith(busy: true));
    try {
      final message = await action();
      if (isClosed) return;
      emit(state.copyWith(message: message));
      await load();
    } catch (e) {
      if (!isClosed) emit(state.copyWith(message: userErrorText(e)));
    } finally {
      if (!isClosed) emit(state.copyWith(busy: false));
    }
  }
}
