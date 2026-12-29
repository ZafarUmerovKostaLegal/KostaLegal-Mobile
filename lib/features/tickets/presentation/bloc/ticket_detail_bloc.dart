import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/auth/org_roles.dart';
import '../../domain/entities/ticket.dart';
import '../../domain/entities/ticket_partner.dart';
import '../../domain/entities/ticket_write.dart';
import '../../domain/repositories/tickets_live.dart';
import '../../domain/repositories/tickets_repository.dart';
import '../../domain/use_cases/ticket_workflows.dart';
import '../../domain/utils/ticket_rules.dart';

abstract class TicketDetailEvent extends Equatable {
  const TicketDetailEvent();
  @override
  List<Object?> get props => [];
}

class TicketDetailStarted extends TicketDetailEvent {
  const TicketDetailStarted({
    required this.uuid,
    required this.meId,
    this.role,
    this.position,
  });

  final String uuid;
  final int meId;
  final String? role;
  final String? position;

  @override
  List<Object?> get props => [uuid, meId, role, position];
}

class TicketDetailRefreshed extends TicketDetailEvent {
  const TicketDetailRefreshed({this.silent = false});

  final bool silent;

  @override
  List<Object?> get props => [silent];
}

class TicketDetailStatusChanged extends TicketDetailEvent {
  const TicketDetailStatusChanged(this.status);
  final String status;
  @override
  List<Object?> get props => [status];
}

class TicketDetailCommentSubmitted extends TicketDetailEvent {
  const TicketDetailCommentSubmitted(this.content);
  final String content;
  @override
  List<Object?> get props => [content];
}

class TicketDetailUpdated extends TicketDetailEvent {
  const TicketDetailUpdated({
    this.theme,
    this.description,
    this.category,
    this.priority,
    this.status,
    this.clearAttachment = false,
    this.attachmentPath,
    this.attachmentFileName,
  });

  final String? theme;
  final String? description;
  final String? category;
  final String? priority;
  final String? status;
  final bool clearAttachment;
  final String? attachmentPath;
  final String? attachmentFileName;

  @override
  List<Object?> get props => [
    theme,
    description,
    category,
    priority,
    status,
    clearAttachment,
    attachmentPath,
    attachmentFileName,
  ];
}

class _EditRequested extends TicketDetailUpdated {
  _EditRequested(UpdateTicketInput draft, this.result)
    : super(
        theme: draft.theme,
        description: draft.description,
        category: draft.category,
        priority: draft.priority,
        status: draft.status,
        clearAttachment: draft.clearAttachment,
        attachmentPath: draft.attachmentPath,
        attachmentFileName: draft.attachmentFileName,
      );

  final Completer<void> result;
}

class _DecisionRequested extends TicketDetailEvent {
  const _DecisionRequested(this.send, this.result);

  final Future<Ticket> Function(String uuid) send;
  final Completer<void> result;
}

abstract class TicketDetailState extends Equatable {
  const TicketDetailState();
  @override
  List<Object?> get props => [];
}

class TicketDetailInitial extends TicketDetailState {
  const TicketDetailInitial();
}

class TicketDetailLoading extends TicketDetailState {
  const TicketDetailLoading();
}

class TicketDetailReady extends TicketDetailState {
  const TicketDetailReady({
    required this.uuid,
    required this.meId,
    required this.role,
    this.position,
    required this.ticket,
    required this.comments,
    required this.statuses,
    required this.priorities,
    required this.displayNames,
    this.updatingStatus = false,
    this.saving = false,
    this.sendingComment = false,
    this.savedFlash = false,
    this.deciding = false,
    this.errorMessage,
  });

  final String uuid;
  final int meId;
  final String? role;
  final String? position;
  final Ticket ticket;
  final List<TicketComment> comments;
  final List<TicketLookupItem> statuses;
  final List<TicketLookupItem> priorities;
  final Map<int, String> displayNames;
  final bool updatingStatus;
  final bool saving;
  final bool sendingComment;
  final bool savedFlash;
  final bool deciding;
  final String? errorMessage;

  bool get canManage => canManageTicket(
    role: role,
    position: position,
    currentUserId: meId,
    ticketAuthorId: ticket.createdByUserId,
  );

  bool get canDecide => canDecideTicket(ticket, meId);

  String labelFor(int userId) {
    if (userId == meId) return 'Вы';
    return displayNames[userId] ?? 'Пользователь';
  }

  TicketDetailReady copyWith({
    Ticket? ticket,
    List<TicketComment>? comments,
    List<TicketLookupItem>? statuses,
    List<TicketLookupItem>? priorities,
    Map<int, String>? displayNames,
    bool? updatingStatus,
    bool? saving,
    bool? sendingComment,
    bool? savedFlash,
    bool? deciding,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TicketDetailReady(
      uuid: uuid,
      meId: meId,
      role: role,
      position: position,
      ticket: ticket ?? this.ticket,
      comments: comments ?? this.comments,
      statuses: statuses ?? this.statuses,
      priorities: priorities ?? this.priorities,
      displayNames: displayNames ?? this.displayNames,
      updatingStatus: updatingStatus ?? this.updatingStatus,
      saving: saving ?? this.saving,
      sendingComment: sendingComment ?? this.sendingComment,
      savedFlash: savedFlash ?? this.savedFlash,
      deciding: deciding ?? this.deciding,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [
    uuid,
    meId,
    role,
    ticket,
    comments,
    statuses,
    priorities,
    displayNames,
    updatingStatus,
    saving,
    sendingComment,
    savedFlash,
    deciding,
    errorMessage,
  ];
}

class TicketDetailFailure extends TicketDetailState {
  const TicketDetailFailure(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

class TicketDetailBloc extends Bloc<TicketDetailEvent, TicketDetailState> {
  TicketDetailBloc({
    required TicketsRepository repository,
    TicketsLive? live,
    this.syncDelay = const Duration(milliseconds: 120),
  }) : _repository = repository,
       _queries = TicketQueries(repository),
       _writes = TicketWrites(repository),
       _approvals = TicketApprovals(repository),
       super(const TicketDetailInitial()) {
    on<TicketDetailStarted>(_onStarted);
    on<TicketDetailRefreshed>(_onRefreshed);
    on<TicketDetailStatusChanged>(_onStatusChanged);
    on<TicketDetailUpdated>(_onUpdated);
    on<TicketDetailCommentSubmitted>(_onComment);
    on<_DecisionRequested>(_onDecision);
    _events = live?.events.listen((event) {
      final current = state;
      if (current is! TicketDetailReady || !event.touches(current.uuid)) {
        return;
      }
      _sync?.cancel();
      _sync = Timer(syncDelay, () {
        if (!isClosed) add(const TicketDetailRefreshed(silent: true));
      });
    });
  }

  final TicketsRepository _repository;
  final TicketQueries _queries;
  final TicketWrites _writes;
  final TicketApprovals _approvals;
  final Duration syncDelay;
  StreamSubscription<Object?>? _events;
  Timer? _sync;
  int _session = 0;
  int _dataRevision = 0;

  Future<void> edit(UpdateTicketInput draft) {
    final result = Completer<void>();
    add(_EditRequested(draft, result));
    return result.future;
  }

  Future<List<TicketPartner>> partners() => _approvals.partners();

  Future<Uint8List> attachment(String path) => _repository.attachment(path);

  Future<void> submitForApproval(int partnerId) =>
      _decide((uuid) => _approvals.submit(uuid, partnerId));

  Future<void> approve() => _decide(_approvals.approve);

  Future<void> reject(String comment) =>
      _decide((uuid) => _approvals.reject(uuid, comment));

  Future<void> _decide(Future<Ticket> Function(String uuid) send) {
    final result = Completer<void>();
    add(_DecisionRequested(send, result));
    return result.future;
  }

  @override
  Future<void> close() async {
    _sync?.cancel();
    await _events?.cancel();
    return super.close();
  }

  TicketDetailReady? _readyFor(int session) {
    final latest = state;
    return session == _session && latest is TicketDetailReady ? latest : null;
  }

  Future<void> _onStarted(
    TicketDetailStarted event,
    Emitter<TicketDetailState> emit,
  ) async {
    final session = ++_session;
    emit(const TicketDetailLoading());
    try {
      final details = await _queries.details(event.uuid);
      final lookups = await _queries.lookups();
      if (session != _session) return;
      emit(
        TicketDetailReady(
          uuid: event.uuid,
          meId: event.meId,
          role: event.role,
          position: event.position,
          ticket: details.ticket,
          comments: details.comments,
          statuses: lookups.statuses,
          priorities: lookups.priorities,
          displayNames: details.displayNames,
        ),
      );
    } catch (e) {
      if (session == _session) emit(TicketDetailFailure(userErrorText(e)));
    }
  }

  Future<void> _onRefreshed(
    TicketDetailRefreshed event,
    Emitter<TicketDetailState> emit,
  ) async {
    final current = state;
    if (current is! TicketDetailReady) return;
    final session = _session;
    final revision = ++_dataRevision;
    try {
      final details = await _queries.details(current.uuid);
      final latest = _readyFor(session);
      if (latest == null || revision != _dataRevision) return;
      emit(
        latest.copyWith(
          ticket: details.ticket,
          comments: details.comments,
          displayNames: {...latest.displayNames, ...details.displayNames},
          clearError: true,
        ),
      );
    } catch (e) {
      final latest = _readyFor(session);
      if (!event.silent && latest != null && revision == _dataRevision) {
        emit(latest.copyWith(errorMessage: userErrorText(e)));
      }
    }
  }

  Future<void> _onStatusChanged(
    TicketDetailStatusChanged event,
    Emitter<TicketDetailState> emit,
  ) async {
    final current = state;
    if (current is! TicketDetailReady ||
        !current.canManage ||
        current.saving ||
        current.updatingStatus) {
      return;
    }
    final session = _session;
    emit(current.copyWith(updatingStatus: true, clearError: true));
    try {
      final updated = await _repository.updateTicket(
        current.uuid,
        UpdateTicketInput(status: event.status),
      );
      final latest = _readyFor(session);
      if (latest != null) {
        _dataRevision++;
        emit(latest.copyWith(ticket: updated, updatingStatus: false));
      }
    } catch (e) {
      final latest = _readyFor(session);
      if (latest != null) {
        emit(
          latest.copyWith(
            updatingStatus: false,
            errorMessage: userErrorText(e),
          ),
        );
      }
    }
  }

  Future<void> _onDecision(
    _DecisionRequested event,
    Emitter<TicketDetailState> emit,
  ) async {
    final current = state;
    if (current is! TicketDetailReady ||
        current.deciding ||
        current.updatingStatus ||
        current.saving) {
      event.result.completeError(StateError('Действие уже выполняется'));
      return;
    }
    final session = _session;
    emit(current.copyWith(deciding: true, clearError: true));
    try {
      final updated = await event.send(current.uuid);
      Map<int, String> names = const {};
      if (updated.partnerUserId case final partner?
          when !current.displayNames.containsKey(partner)) {
        try {
          names = await _repository.resolveDisplayNames([partner]);
        } catch (_) {}
      }
      final latest = _readyFor(session);
      if (latest != null) {
        _dataRevision++;
        emit(
          latest.copyWith(
            ticket: updated,
            displayNames: {...latest.displayNames, ...names},
            deciding: false,
          ),
        );
      }
      event.result.complete();
    } catch (e) {
      final latest = _readyFor(session);
      if (latest != null) emit(latest.copyWith(deciding: false));
      event.result.completeError(e);
    }
  }

  Future<void> _onUpdated(
    TicketDetailUpdated event,
    Emitter<TicketDetailState> emit,
  ) async {
    final current = state;
    final result = event is _EditRequested ? event.result : null;
    if (current is! TicketDetailReady ||
        !current.canManage ||
        current.saving ||
        current.updatingStatus) {
      result?.completeError(StateError('Редактирование тикета недоступно'));
      return;
    }

    final session = _session;
    emit(current.copyWith(saving: true, savedFlash: false, clearError: true));
    try {
      final updated = await _writes.edit(
        current.uuid,
        current.ticket,
        UpdateTicketInput(
          theme: event.theme,
          description: event.description,
          category: event.category,
          priority: event.priority,
          status: event.status,
          clearAttachment: event.clearAttachment,
          attachmentPath: event.attachmentPath,
          attachmentFileName: event.attachmentFileName,
        ),
      );
      final latest = _readyFor(session);
      if (latest != null) {
        if (updated != null) _dataRevision++;
        emit(latest.copyWith(ticket: updated, saving: false, savedFlash: true));
      }
      result?.complete();
    } catch (e) {
      final latest = _readyFor(session);
      if (latest != null) {
        emit(
          latest.copyWith(
            saving: false,
            errorMessage: result == null ? userErrorText(e) : null,
          ),
        );
      }
      result?.completeError(e);
    }
  }

  Future<void> _onComment(
    TicketDetailCommentSubmitted event,
    Emitter<TicketDetailState> emit,
  ) async {
    final current = state;
    if (current is! TicketDetailReady) return;
    final text = event.content.trim();
    if (text.isEmpty || current.sendingComment) return;
    final session = _session;
    emit(current.copyWith(sendingComment: true, clearError: true));
    try {
      final comment = await _repository.addComment(current.uuid, text);
      Map<int, String> names = const {};
      try {
        names = await _repository.resolveDisplayNames([comment.userId]);
      } catch (_) {}
      final latest = _readyFor(session);
      if (latest != null) {
        _dataRevision++;
        emit(
          latest.copyWith(
            comments: latest.comments.any((item) => item.id == comment.id)
                ? latest.comments
                : [...latest.comments, comment],
            displayNames: {...latest.displayNames, ...names},
            sendingComment: false,
          ),
        );
      }
    } catch (e) {
      final latest = _readyFor(session);
      if (latest != null) {
        emit(
          latest.copyWith(
            sendingComment: false,
            errorMessage: userErrorText(e),
          ),
        );
      }
    }
  }
}
