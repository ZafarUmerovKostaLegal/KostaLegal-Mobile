import 'dart:typed_data';

import '../domain/entities/ticket.dart';
import '../domain/entities/ticket_partner.dart';
import '../domain/entities/ticket_write.dart';
import '../domain/repositories/tickets_repository.dart';
import 'tickets_remote_data_source.dart';

class TicketsRepositoryImpl implements TicketsRepository {
  TicketsRepositoryImpl({required TicketsRemoteDataSource remote})
    : _remote = remote;

  final TicketsRemoteDataSource _remote;

  @override
  Future<List<Ticket>> getTickets({String? status, String? priority}) {
    return _remote.fetchTickets(status: status, priority: priority);
  }

  @override
  Future<Ticket> getTicket(String uuid) => _remote.fetchTicket(uuid);

  @override
  Future<List<TicketComment>> getComments(String uuid) =>
      _remote.fetchComments(uuid);

  @override
  Future<TicketComment> addComment(String uuid, String content) =>
      _remote.addComment(uuid, content);

  @override
  Future<Ticket> createTicket(CreateTicketInput input) =>
      _remote.createTicket(input);

  @override
  Future<Ticket> updateTicket(String uuid, UpdateTicketInput input) =>
      _remote.updateTicket(uuid, input);

  @override
  Future<Ticket> submitForApproval(String uuid, int partnerId) =>
      _remote.submitForApproval(uuid, partnerId);

  @override
  Future<Ticket> approve(String uuid) => _remote.approve(uuid);

  @override
  Future<Ticket> reject(String uuid, String comment) =>
      _remote.reject(uuid, comment);

  @override
  Future<List<TicketPartner>> getPartners() => _remote.fetchPartners();

  @override
  Future<Uint8List> attachment(String path) => _remote.fetchAttachment(path);

  @override
  Future<List<TicketLookupItem>> getStatuses() => _remote.fetchStatuses();

  @override
  Future<List<TicketLookupItem>> getPriorities() => _remote.fetchPriorities();

  @override
  Future<Map<int, String>> resolveDisplayNames(List<int> userIds) =>
      _remote.fetchPublicDisplayNames(userIds);
}
