import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/auth/org_roles.dart';
import '../../domain/entities/ticket.dart';
import '../../domain/entities/ticket_write.dart';
import '../../domain/repositories/tickets_live.dart';
import '../../domain/repositories/tickets_repository.dart';
import '../../domain/use_cases/ticket_workflows.dart';
import '../../domain/utils/ticket_rules.dart';

abstract class TicketsListEvent extends Equatable {
  const TicketsListEvent();
  @override
  List<Object?> get props => [];
}

class TicketsListStarted extends TicketsListEvent {
  const TicketsListStarted({required this.meId, this.role});
  final int meId;
  final String? role;
  @override
  List<Object?> get props => [meId, role];
}

class TicketsListRefreshed extends TicketsListEvent {
  const TicketsListRefreshed();
}

class TicketsListStatusFilterChanged extends TicketsListEvent {
  const TicketsListStatusFilterChanged(this.status);
  final String? status;
  @override
  List<Object?> get props => [status];
}

class TicketsListPriorityFilterChanged extends TicketsListEvent {
  const TicketsListPriorityFilterChanged(this.priority);
  final String? priority;
  @override
  List<Object?> get props => [priority];
}

class TicketsListFiltersCleared extends TicketsListEvent {
  const TicketsListFiltersCleared();
}

class TicketsListSearchChanged extends TicketsListEvent {
  const TicketsListSearchChanged(this.query);
  final String query;
  @override
  List<Object?> get props => [query];
}

class TicketsListCreateSubmitted extends TicketsListEvent {
  const TicketsListCreateSubmitted({
    required this.theme,
    required this.description,
    required this.category,
    required this.priority,
    this.attachmentPath,
    this.attachmentFileName,
  });

  final String theme;
  final String description;
  final String category;
  final String priority;
  final String? attachmentPath;
  final String? attachmentFileName;

  @override
  List<Object?> get props => [
    theme,
    description,
    category,
    priority,
    attachmentPath,
    attachmentFileName,
  ];
}

class _CreateRequested extends TicketsListCreateSubmitted {
  _CreateRequested(CreateTicketInput draft, this.result)
    : super(
        theme: draft.theme,
        description: draft.description,
        category: draft.category,
        priority: draft.priority,
        attachmentPath: draft.attachmentPath,
        attachmentFileName: draft.attachmentFileName,
      );

  final Completer<String> result;
}

class _ListSynced extends TicketsListEvent {
  const _ListSynced();
}

abstract class TicketsListState extends Equatable {
  const TicketsListState();
  @override
  List<Object?> get props => [];
}

class TicketsListInitial extends TicketsListState {
  const TicketsListInitial();
}

class TicketsListLoading extends TicketsListState {
  const TicketsListLoading();
}

class TicketsListReady extends TicketsListState {
  const TicketsListReady({
    required this.meId,
    required this.role,
    required this.tickets,
    required this.statuses,
    required this.priorities,
    required this.displayNames,
    this.statusFilter,
    this.priorityFilter,
    this.searchQuery = '',
    this.refreshing = false,
    this.creating = false,
    this.createdTicketUuid,
    this.errorMessage,
  });

  final int meId;
  final String? role;
  final List<Ticket> tickets;
  final List<TicketLookupItem> statuses;
  final List<TicketLookupItem> priorities;
  final Map<int, String> displayNames;
  final String? statusFilter;
  final String? priorityFilter;
  final String searchQuery;
  final bool refreshing;
  final bool creating;
  final String? createdTicketUuid;
  final String? errorMessage;

  bool get canCreate => !isItOrgRole(role);

  bool get hasActiveFilters => statusFilter != null || priorityFilter != null;

  TicketStats get stats {
    var inProgress = 0;
    var closed = 0;
    var impossible = 0;
    for (final t in tickets) {
      switch (ticketStatsBucket(t.status)) {
        case TicketStatsBucket.inProgress:
          inProgress++;
        case TicketStatsBucket.closed:
          closed++;
        case TicketStatsBucket.impossible:
          impossible++;
        case TicketStatsBucket.open:
          break;
      }
    }
    return TicketStats(
      total: tickets.length,
      inProgress: inProgress,
      closed: closed,
      impossible: impossible,
    );
  }

  List<Ticket> get visibleTickets {
    final q = searchQuery.trim().toLowerCase();
    return tickets.where((t) {
      if (statusFilter != null && t.status != statusFilter) return false;
      if (priorityFilter != null && t.priority != priorityFilter) return false;
      if (q.isEmpty) return true;
      return t.theme.toLowerCase().contains(q) ||
          t.description.toLowerCase().contains(q);
    }).toList();
  }

  String authorName(int userId) => displayNames[userId] ?? 'Пользователь';

  String statusLabel(String value) {
    for (final s in statuses) {
      if (s.value == value) return s.label;
    }
    return value;
  }

  String priorityLabel(String value) {
    for (final p in priorities) {
      if (p.value == value) return p.label;
    }
    return value;
  }

  String? resolveStatusValue(TicketStatsBucket bucket) {
    switch (bucket) {
      case TicketStatsBucket.inProgress:
        for (final s in statuses) {
          if (s.value == 'in_progress' ||
              ticketStatusKind(s.value) == TicketStatusKind.inProgress ||
              ticketStatusKind(s.label) == TicketStatusKind.inProgress) {
            return s.value;
          }
        }
        return 'in_progress';
      case TicketStatsBucket.closed:
        for (final s in statuses) {
          if (s.value == 'closed' ||
              ticketStatusKind(s.value) == TicketStatusKind.closed ||
              ticketStatusKind(s.label) == TicketStatusKind.closed) {
            return s.value;
          }
        }
        return 'closed';
      case TicketStatsBucket.impossible:
        for (final s in statuses) {
          if (s.value == 'impossible' ||
              ticketStatusKind(s.value) == TicketStatusKind.impossible ||
              ticketStatusKind(s.label) == TicketStatusKind.impossible) {
            return s.value;
          }
        }
        return 'impossible';
      case TicketStatsBucket.open:
        return null;
    }
  }

  TicketsListReady copyWith({
    List<Ticket>? tickets,
    List<TicketLookupItem>? statuses,
    List<TicketLookupItem>? priorities,
    Map<int, String>? displayNames,
    String? statusFilter,
    bool clearStatusFilter = false,
    String? priorityFilter,
    bool clearPriorityFilter = false,
    String? searchQuery,
    bool? refreshing,
    bool? creating,
    String? createdTicketUuid,
    bool clearCreatedTicketUuid = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TicketsListReady(
      meId: meId,
      role: role,
      tickets: tickets ?? this.tickets,
      statuses: statuses ?? this.statuses,
      priorities: priorities ?? this.priorities,
      displayNames: displayNames ?? this.displayNames,
      statusFilter: clearStatusFilter
          ? null
          : (statusFilter ?? this.statusFilter),
      priorityFilter: clearPriorityFilter
          ? null
          : (priorityFilter ?? this.priorityFilter),
      searchQuery: searchQuery ?? this.searchQuery,
      refreshing: refreshing ?? this.refreshing,
      creating: creating ?? this.creating,
      createdTicketUuid: clearCreatedTicketUuid
          ? null
          : (createdTicketUuid ?? this.createdTicketUuid),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    meId,
    role,
    tickets,
    statuses,
    priorities,
    displayNames,
    statusFilter,
    priorityFilter,
    searchQuery,
    refreshing,
    creating,
    createdTicketUuid,
    errorMessage,
  ];
}

class TicketsListFailure extends TicketsListState {
  const TicketsListFailure(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

class TicketsListBloc extends Bloc<TicketsListEvent, TicketsListState> {
  TicketsListBloc({
    required TicketsRepository repository,
    TicketsLive? live,
    Duration syncDelay = const Duration(milliseconds: 120),
  }) : _queries = TicketQueries(repository),
       _writes = TicketWrites(repository),
       super(const TicketsListInitial()) {
    on<TicketsListStarted>(_onStarted);
    on<TicketsListRefreshed>(_onRefreshed);
    on<TicketsListStatusFilterChanged>(_onStatusFilter);
    on<TicketsListPriorityFilterChanged>(_onPriorityFilter);
    on<TicketsListFiltersCleared>(_onFiltersCleared);
    on<TicketsListSearchChanged>(_onSearch);
    on<TicketsListCreateSubmitted>(_onCreate);
    on<_ListSynced>(_onSynced);
    _events = live?.events.listen((_) {
      _sync?.cancel();
      _sync = Timer(syncDelay, () {
        if (!isClosed) add(const _ListSynced());
      });
    });
  }

  StreamSubscription<Object?>? _events;
  Timer? _sync;
  int _syncRevision = 0;

  @override
  Future<void> close() async {
    _sync?.cancel();
    await _events?.cancel();
    return super.close();
  }

  Future<void> _onSynced(
    _ListSynced event,
    Emitter<TicketsListState> emit,
  ) async {
    if (state is! TicketsListReady) return;
    final revision = _listingRevision;
    final sync = ++_syncRevision;
    try {
      final listing = await _queries.listing();
      final latest = state;
      if (latest is! TicketsListReady ||
          revision != _listingRevision ||
          sync != _syncRevision) {
        return;
      }
      emit(
        latest.copyWith(
          tickets: listing.tickets,
          displayNames: {...latest.displayNames, ...listing.displayNames},
        ),
      );
    } catch (_) {
      return;
    }
  }

  final TicketQueries _queries;
  final TicketWrites _writes;
  int _listingRevision = 0;

  Future<String> create(CreateTicketInput draft) {
    final result = Completer<String>();
    add(_CreateRequested(draft, result));
    return result.future;
  }

  Future<void> _onStarted(
    TicketsListStarted event,
    Emitter<TicketsListState> emit,
  ) async {
    final revision = ++_listingRevision;
    emit(const TicketsListLoading());
    try {
      late TicketListing listing;
      late TicketLookups lookups;
      await Future.wait<void>([
        _queries.listing().then((value) => listing = value),
        _queries.lookups().then((value) => lookups = value),
      ]);
      if (revision != _listingRevision) return;
      emit(
        TicketsListReady(
          meId: event.meId,
          role: event.role,
          tickets: listing.tickets,
          statuses: lookups.statuses,
          priorities: lookups.priorities,
          displayNames: listing.displayNames,
        ),
      );
    } catch (e) {
      if (revision == _listingRevision)
        emit(TicketsListFailure(userErrorText(e)));
    }
  }

  Future<void> _onRefreshed(
    TicketsListRefreshed event,
    Emitter<TicketsListState> emit,
  ) async {
    final current = state;
    if (current is! TicketsListReady || current.refreshing) return;
    final revision = _listingRevision;
    emit(current.copyWith(refreshing: true, clearError: true));
    try {
      final listing = await _queries.listing();
      final latest = state;
      if (latest is! TicketsListReady || revision != _listingRevision) return;
      emit(
        latest.copyWith(
          tickets: listing.tickets,
          displayNames: {...latest.displayNames, ...listing.displayNames},
          refreshing: false,
        ),
      );
    } catch (e) {
      final latest = state;
      if (latest is TicketsListReady && revision == _listingRevision) {
        emit(
          latest.copyWith(refreshing: false, errorMessage: userErrorText(e)),
        );
      }
    }
  }

  void _onStatusFilter(
    TicketsListStatusFilterChanged event,
    Emitter<TicketsListState> emit,
  ) {
    final current = state;
    if (current is! TicketsListReady) return;
    emit(
      current.copyWith(
        statusFilter: event.status,
        clearStatusFilter: event.status == null,
      ),
    );
  }

  void _onPriorityFilter(
    TicketsListPriorityFilterChanged event,
    Emitter<TicketsListState> emit,
  ) {
    final current = state;
    if (current is! TicketsListReady) return;
    emit(
      current.copyWith(
        priorityFilter: event.priority,
        clearPriorityFilter: event.priority == null,
      ),
    );
  }

  void _onFiltersCleared(
    TicketsListFiltersCleared event,
    Emitter<TicketsListState> emit,
  ) {
    final current = state;
    if (current is! TicketsListReady) return;
    emit(current.copyWith(clearStatusFilter: true, clearPriorityFilter: true));
  }

  void _onSearch(
    TicketsListSearchChanged event,
    Emitter<TicketsListState> emit,
  ) {
    final current = state;
    if (current is! TicketsListReady) return;
    emit(current.copyWith(searchQuery: event.query));
  }

  Future<void> _onCreate(
    TicketsListCreateSubmitted event,
    Emitter<TicketsListState> emit,
  ) async {
    final current = state;
    final result = event is _CreateRequested ? event.result : null;
    if (current is! TicketsListReady ||
        !current.canCreate ||
        current.creating) {
      result?.completeError(StateError('Создание тикета недоступно'));
      return;
    }

    final revision = _listingRevision;
    emit(
      current.copyWith(
        creating: true,
        clearError: true,
        clearCreatedTicketUuid: true,
      ),
    );
    try {
      final created = await _writes.create(
        CreateTicketInput(
          theme: event.theme,
          description: event.description,
          category: event.category,
          priority: event.priority,
          attachmentPath: event.attachmentPath,
          attachmentFileName: event.attachmentFileName,
        ),
        current.priorities,
      );
      TicketListing? listing;
      String? refreshError;
      try {
        listing = await _queries.listing();
      } catch (e) {
        refreshError = userErrorText(e);
      }
      final latest = state;
      if (latest is TicketsListReady && revision == _listingRevision) {
        _listingRevision++;
        final tickets = listing?.tickets ?? latest.tickets;
        emit(
          latest.copyWith(
            tickets: tickets.any((ticket) => ticket.uuid == created.uuid)
                ? tickets
                : [created, ...tickets],
            displayNames: {...latest.displayNames, ...?listing?.displayNames},
            refreshing: false,
            creating: false,
            createdTicketUuid: created.uuid,
            errorMessage: refreshError,
            clearError: refreshError == null,
          ),
        );
      }
      result?.complete(created.uuid);
    } catch (e) {
      final latest = state;
      if (latest is TicketsListReady && revision == _listingRevision) {
        emit(latest.copyWith(creating: false, errorMessage: userErrorText(e)));
      }
      result?.completeError(e);
    }
  }
}
