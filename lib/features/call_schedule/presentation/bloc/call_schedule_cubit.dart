import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../domain/call_logic.dart';
import '../../domain/call_models.dart';
import '../../domain/call_repository.dart';

class CallScheduleState extends Equatable {
  const CallScheduleState({
    required this.today,
    required this.selected,
    this.mailbox,
    this.calendarId = defaultCalendarId,
    this.events = const [],
    this.fileCounts = const {},
    this.loading = true,
    this.error,
  });

  final DateTime today;
  final DateTime selected;
  final CallMailbox? mailbox;
  final String calendarId;
  final List<CallEvent> events;
  final Map<String, int> fileCounts;
  final bool loading;
  final String? error;

  DateTime get month => DateTime(selected.year, selected.month);

  CallScheduleState copyWith({
    DateTime? today,
    DateTime? selected,
    CallMailbox? mailbox,
    String? calendarId,
    List<CallEvent>? events,
    Map<String, int>? fileCounts,
    bool? loading,
    String? Function()? error,
  }) => CallScheduleState(
    today: today ?? this.today,
    selected: selected ?? this.selected,
    mailbox: mailbox ?? this.mailbox,
    calendarId: calendarId ?? this.calendarId,
    events: events ?? this.events,
    fileCounts: fileCounts ?? this.fileCounts,
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [
    today,
    selected,
    mailbox,
    calendarId,
    events,
    fileCounts,
    loading,
    error,
  ];
}

class CallScheduleCubit extends Cubit<CallScheduleState> {
  CallScheduleCubit({
    required CallRepository repository,
    DateTime Function() now = DateTime.now,
  }) : _repository = repository,
       _now = now,
       super(
         CallScheduleState(today: callDay(now()), selected: callDay(now())),
       );

  final CallRepository _repository;
  final DateTime Function() _now;
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    bool stale() => isClosed || request != _request;
    emit(
      state.copyWith(today: callDay(_now()), loading: true, error: () => null),
    );
    try {
      var calendarId = state.calendarId;
      if (state.mailbox == null) {
        final mailbox = await _repository.mailbox();
        if (stale()) return;
        calendarId = calendarOptions(mailbox.calendars).first.id;
        emit(state.copyWith(mailbox: mailbox, calendarId: calendarId));
      }
      final from = state.month;
      final to = DateTime(from.year, from.month + 1);
      final counts = _repository
          .fileCounts(from, DateTime(to.year, to.month, 0))
          .catchError((Object _) => const <String, int>{});
      final events = await _repository.events(
        from: from,
        to: to,
        calendarId: calendarId,
      );
      final fileCounts = await counts;
      if (stale()) return;
      emit(
        state.copyWith(events: events, fileCounts: fileCounts, loading: false),
      );
    } catch (e) {
      if (stale()) return;
      emit(state.copyWith(loading: false, error: () => userErrorText(e)));
    }
  }

  void select(DateTime day) {
    final next = callDay(day);
    final sameMonth =
        next.year == state.selected.year && next.month == state.selected.month;
    emit(
      sameMonth
          ? state.copyWith(selected: next)
          : state.copyWith(
              selected: next,
              events: const [],
              fileCounts: const {},
            ),
    );
    if (!sameMonth) load();
  }

  void stepMonth(int delta) {
    final month = DateTime(state.month.year, state.month.month + delta);
    final today = state.today;
    select(
      today.year == month.year && today.month == month.month ? today : month,
    );
  }

  void selectCalendar(String id) {
    if (id == state.calendarId) return;
    emit(state.copyWith(calendarId: id, events: const []));
    load();
  }

  Future<String?> create(CallDraft draft) async {
    try {
      await _repository.create(draft, calendarId: state.calendarId);
    } catch (e) {
      return userErrorText(e);
    }
    if (!isClosed) {
      emit(state.copyWith(selected: callDay(draft.start)));
      await load();
    }
    return null;
  }

  void setFileCount(DateTime day, int count) {
    if (isClosed) return;
    emit(
      state.copyWith(fileCounts: {...state.fileCounts, callYmd(day): count}),
    );
  }
}
