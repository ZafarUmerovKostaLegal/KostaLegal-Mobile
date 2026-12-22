import '../entities/ticket.dart';
import '../entities/ticket_write.dart';

abstract class TicketsRepository {
  Future<List<Ticket>> getTickets({String? status, String? priority});

  Future<Ticket> getTicket(String uuid);
  Future<List<TicketComment>> getComments(String uuid);
  Future<TicketComment> addComment(String uuid, String content);
  Future<Ticket> createTicket(CreateTicketInput input);
  Future<Ticket> updateTicket(String uuid, UpdateTicketInput input);
  Future<List<TicketLookupItem>> getStatuses();
  Future<List<TicketLookupItem>> getPriorities();
  Future<Map<int, String>> resolveDisplayNames(List<int> userIds);
}
