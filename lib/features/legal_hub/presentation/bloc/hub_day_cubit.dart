import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/hub_logic.dart';
import '../../domain/hub_models.dart';
import '../../domain/hub_repository.dart';

class HubDayState extends Equatable {
  const HubDayState({
    required this.day,
    this.people = const [],
    this.timeDenied = false,
    this.loading = true,
    this.error,
  });

  final DateTime day;
  final List<HubDayPerson> people;
  final bool timeDenied;
  final bool loading;
  final String? error;

  @override
  List<Object?> get props => [day, people, timeDenied, loading, error];
}

class HubDayCubit extends Cubit<HubDayState> {
  HubDayCubit({required HubRepository repository, required DateTime today})
    : _repository = repository,
      today = DateTime(today.year, today.month, today.day),
      super(HubDayState(day: DateTime(today.year, today.month, today.day)));

  final HubRepository _repository;
  final DateTime today;
  int _request = 0;

  void shift(int days) =>
      show(DateTime(state.day.year, state.day.month, state.day.day + days));

  void show(DateTime day) {
    if (isClosed || day == state.day || day.isAfter(today)) return;
    emit(HubDayState(day: day));
    load();
  }

  Future<void> load() async {
    if (isClosed) return;
    final request = ++_request;
    final day = state.day;
    bool stale() => isClosed || request != _request;
    emit(
      HubDayState(day: day, people: state.people, timeDenied: state.timeDenied),
    );
    try {
      final result = await _repository.day(day);
      if (stale()) return;
      emit(
        HubDayState(
          day: day,
          people: sortHubDay(result.people),
          timeDenied: result.timeDenied,
          loading: false,
        ),
      );
    } catch (e) {
      if (stale()) return;
      emit(HubDayState(day: day, loading: false, error: userErrorText(e)));
    }
  }
}
