import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/exceptions.dart';
import '../domain/santa_models.dart';

class SantaState extends Equatable {
  const SantaState({this.mine, this.error, this.hidden = false});

  final SantaMine? mine;
  final String? error;
  final bool hidden;

  @override
  List<Object?> get props => [mine, error, hidden];
}

class SantaCubit extends Cubit<SantaState> {
  SantaCubit(this._repository)
    : super(SantaState(hidden: _repository.nameHidden));

  final SantaRepository _repository;

  Future<void> load() async {
    try {
      final mine = await _repository.mine();
      if (!isClosed) emit(SantaState(mine: mine, hidden: state.hidden));
    } catch (error) {
      if (isClosed) return;
      emit(
        SantaState(
          mine: state.mine,
          hidden: state.hidden,
          error: userErrorText(error),
        ),
      );
    }
  }

  Future<String> reveal() => _repository.reveal();

  void setHidden(bool hidden) {
    _repository.setNameHidden(hidden).ignore();
    emit(SantaState(mine: state.mine, error: state.error, hidden: hidden));
  }
}

class SantaAdminState extends Equatable {
  const SantaAdminState({
    this.admin,
    this.people = const [],
    this.draft = const SantaDraft(),
    this.busy = false,
    this.message,
    this.failed = false,
  });

  final SantaAdmin? admin;
  final List<SantaPerson> people;
  final SantaDraft draft;
  final bool busy;
  final String? message;
  final bool failed;

  bool get drawn => admin?.game?.drawn ?? false;
  Set<int> get picked => {for (final p in draft.participants) p.id};
  Set<int> get locked =>
      drawn ? {for (final p in admin!.participants) p.id} : const {};
  int get added => drawn ? picked.difference(locked).length : 0;
  bool get canDraw => !busy && picked.length >= santaMinPeople;

  List<SantaPerson> search(String query) {
    final needle = query.trim().toLowerCase();
    final found = [
      for (final p in people)
        if (needle.isEmpty ||
            p.name.toLowerCase().contains(needle) ||
            p.position.toLowerCase().contains(needle))
          p,
    ];
    final fixed = locked;
    if (fixed.isEmpty) return found;
    return [
      ...found.where((p) => fixed.contains(p.id)),
      ...found.where((p) => !fixed.contains(p.id)),
    ];
  }

  SantaAdminState copyWith({
    SantaAdmin? admin,
    List<SantaPerson>? people,
    SantaDraft? draft,
    bool? busy,
    String? message,
    bool failed = false,
  }) => SantaAdminState(
    admin: admin ?? this.admin,
    people: people ?? this.people,
    draft: draft ?? this.draft,
    busy: busy ?? this.busy,
    message: message,
    failed: failed,
  );

  @override
  List<Object?> get props => [admin, people, draft, busy, message, failed];
}

class SantaAdminCubit extends Cubit<SantaAdminState> {
  SantaAdminCubit(this._repository, {required void Function() onChanged})
    : _onChanged = onChanged,
      super(const SantaAdminState());

  final SantaRepository _repository;
  final void Function() _onChanged;

  SantaAdminState _applied(SantaAdmin admin, {String? message}) {
    final game = admin.game;
    return state.copyWith(
      admin: admin,
      draft: SantaDraft(
        title: game?.title ?? const SantaDraft().title,
        budget: game?.budget ?? '',
        exchangeOn: game?.exchangeOn,
        participants: admin.participants,
      ),
      busy: false,
      message: message,
    );
  }

  void _failed(Object error) {
    if (isClosed) return;
    emit(
      state.copyWith(busy: false, message: userErrorText(error), failed: true),
    );
  }

  Future<void> load() async {
    emit(state.copyWith(busy: true));
    try {
      final (admin, people) = await (
        _repository.admin(),
        _repository.people(),
      ).wait;
      if (isClosed) return;
      final known = {for (final p in people) p.id};
      emit(
        _applied(admin).copyWith(
          people: [
            ...people,
            for (final p in admin.participants)
              if (!known.contains(p.id)) p,
          ],
        ),
      );
    } on ParallelWaitError<
      (SantaAdmin?, List<SantaPerson>?),
      (AsyncError?, AsyncError?)
    > catch (error) {
      _failed((error.errors.$1 ?? error.errors.$2)!.error);
    }
  }

  void edit({String? title, String? budget, DateTime? exchangeOn}) => _draft(
    title: title,
    budget: budget,
    exchangeOn: exchangeOn ?? state.draft.exchangeOn,
  );

  void clearDate() => _draft();

  void _draft({
    String? title,
    String? budget,
    DateTime? exchangeOn,
    List<SantaPerson>? participants,
  }) => emit(
    state.copyWith(
      draft: SantaDraft(
        title: title ?? state.draft.title,
        budget: budget ?? state.draft.budget,
        exchangeOn: exchangeOn,
        participants: participants ?? state.draft.participants,
      ),
    ),
  );

  void _pick(List<SantaPerson> participants) =>
      _draft(exchangeOn: state.draft.exchangeOn, participants: participants);

  void toggle(SantaPerson person) {
    if (state.locked.contains(person.id)) return;
    final current = state.draft.participants;
    _pick(
      state.picked.contains(person.id)
          ? [
              for (final p in current)
                if (p.id != person.id) p,
            ]
          : [...current, person],
    );
  }

  void pickAll(Iterable<SantaPerson> people) {
    final picked = state.picked;
    _pick([
      ...state.draft.participants,
      for (final p in people)
        if (!picked.contains(p.id)) p,
    ]);
  }

  void clear() => _pick(const []);

  Future<void> _run(
    Future<SantaAdmin> Function() action, {
    String? done,
  }) async {
    if (state.busy) return;
    emit(state.copyWith(busy: true));
    try {
      final admin = await action();
      if (isClosed) return;
      emit(_applied(admin, message: done));
      _onChanged();
    } catch (error) {
      _failed(error);
    }
  }

  Future<void> save() => _run(
    () => _repository.save(state.draft),
    done: state.added > 0 ? 'Игроки добавлены' : 'Сохранено',
  );

  Future<void> draw() => _run(() async {
    await _repository.save(state.draft);
    return _repository.draw();
  }, done: 'Жеребьёвка проведена');

  Future<void> reset() => _run(_repository.reset, done: 'Жеребьёвка сброшена');
}
