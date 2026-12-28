import 'dart:typed_data';

import '../entities/ticket.dart';
import '../entities/ticket_partner.dart';
import '../entities/ticket_write.dart';

abstract class TicketsRepository {
  Future<List<Ticket>> getTickets({String? status, String? priority});

  Future<Ticket> getTicket(String uuid);
  Future<List<TicketComment>> getComments(String uuid);
  Future<TicketComment> addComment(String uuid, String content);
  Future<Ticket> createTicket(CreateTicketInput input);
  Future<Ticket> updateTicket(String uuid, UpdateTicketInput input);
  Future<Ticket> submitForApproval(String uuid, int partnerId);
  Future<Ticket> approve(String uuid);
  Future<Ticket> reject(String uuid, String comment);
  Future<List<TicketPartner>> getPartners();
  Future<Uint8List> attachment(String path);
  Future<List<TicketLookupItem>> getStatuses();
  Future<List<TicketLookupItem>> getPriorities();
  Future<Map<int, String>> resolveDisplayNames(List<int> userIds);
}
