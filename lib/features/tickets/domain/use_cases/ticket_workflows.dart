import '../../../../core/error/parallel.dart';
import '../entities/ticket.dart';
import '../entities/ticket_partner.dart';
import '../entities/ticket_write.dart';
import '../repositories/tickets_repository.dart';
import '../utils/ticket_rules.dart';

typedef TicketListing = ({List<Ticket> tickets, Map<int, String> displayNames});

typedef TicketDetails = ({
  Ticket ticket,
  List<TicketComment> comments,
  Map<int, String> displayNames,
});

typedef TicketLookups = ({
  List<TicketLookupItem> statuses,
  List<TicketLookupItem> priorities,
});

class TicketQueries {
  const TicketQueries(this._repository);

  final TicketsRepository _repository;

  Future<TicketListing> listing() async {
    final tickets = await _repository.getTickets();
    final names = await _repository.resolveDisplayNames(
      tickets.map((ticket) => ticket.createdByUserId).toList(),
    );
    return (tickets: tickets, displayNames: names);
  }

  Future<TicketDetails> details(String uuid) async {
    final (ticket, comments) = await unwrapParallel(
      (_repository.getTicket(uuid), _repository.getComments(uuid)).wait,
    );
    final names = await _repository.resolveDisplayNames(
      {
        ticket.createdByUserId,
        ?ticket.partnerUserId,
        ...comments.map((comment) => comment.userId),
      }.toList(),
    );
    return (ticket: ticket, comments: comments, displayNames: names);
  }

  Future<TicketLookups> lookups() async {
    late List<TicketLookupItem> statuses;
    late List<TicketLookupItem> priorities;
    await Future.wait<void>([
      _repository.getStatuses().then((value) => statuses = value),
      _repository.getPriorities().then((value) => priorities = value),
    ]);
    return (statuses: statuses, priorities: priorities);
  }
}

class TicketWrites {
  const TicketWrites(this._repository);

  final TicketsRepository _repository;

  Future<Ticket> create(
    CreateTicketInput draft,
    List<TicketLookupItem> priorities,
  ) async {
    final theme = draft.theme.trim();
    final description = draft.description.trim();
    final category = draft.category.trim();
    final priority = draft.priority.trim();
    if (theme.isEmpty || description.isEmpty) {
      throw const TicketValidationException('Заполните тему и описание');
    }
    return _repository.createTicket(
      CreateTicketInput(
        theme: theme,
        description: description,
        category: category.isEmpty ? 'Общее' : category,
        priority: priority.isEmpty
            ? resolveDefaultTicketPriority(priorities)
            : priority,
        attachmentPath: draft.attachmentPath,
        attachmentFileName: draft.attachmentFileName,
      ),
    );
  }

  Future<Ticket?> edit(
    String uuid,
    Ticket ticket,
    UpdateTicketInput draft,
  ) async {
    final theme = draft.theme?.trim();
    if (theme != null && theme.isEmpty) {
      throw const TicketValidationException('Тема обязательна');
    }
    final input = UpdateTicketInput(
      theme: theme == ticket.theme ? null : theme,
      description: draft.description == ticket.description
          ? null
          : draft.description,
      category: draft.category == ticket.category ? null : draft.category,
      priority: draft.priority == ticket.priority ? null : draft.priority,
      status: draft.status == ticket.status ? null : draft.status,
      clearAttachment: draft.clearAttachment,
      attachmentPath: draft.attachmentPath,
      attachmentFileName: draft.attachmentFileName,
    );
    if (input.isEmpty) return null;
    return _repository.updateTicket(uuid, input);
  }
}

class TicketApprovals {
  const TicketApprovals(this._repository);

  final TicketsRepository _repository;

  Future<List<TicketPartner>> partners() async =>
      [...await _repository.getPartners()]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  Future<Ticket> submit(String uuid, int partnerId) =>
      _repository.submitForApproval(uuid, partnerId);

  Future<Ticket> approve(String uuid) => _repository.approve(uuid);

  Future<Ticket> reject(String uuid, String comment) async {
    final text = comment.trim();
    if (text.isEmpty) {
      throw const TicketValidationException('Укажите причину отказа');
    }
    return _repository.reject(uuid, text);
  }
}

class TicketValidationException implements Exception {
  const TicketValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}
