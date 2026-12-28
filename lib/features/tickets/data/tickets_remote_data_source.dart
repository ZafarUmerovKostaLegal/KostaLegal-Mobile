import 'dart:convert';
import 'dart:typed_data';

import '../../../core/network/api_client.dart';
import '../domain/entities/ticket.dart';
import '../domain/entities/ticket_partner.dart';
import '../domain/entities/ticket_write.dart';
import 'ticket_parsers.dart';

abstract class TicketsRemoteDataSource {
  Future<List<Ticket>> fetchTickets({
    String? status,
    String? priority,
    bool includeArchived = false,
  });

  Future<Ticket> fetchTicket(String uuid);
  Future<List<TicketComment>> fetchComments(String uuid);
  Future<TicketComment> addComment(String uuid, String content);
  Future<Ticket> createTicket(CreateTicketInput input);
  Future<Ticket> updateTicket(String uuid, UpdateTicketInput input);
  Future<Ticket> submitForApproval(String uuid, int partnerId);
  Future<Ticket> approve(String uuid);
  Future<Ticket> reject(String uuid, String comment);
  Future<List<TicketPartner>> fetchPartners();
  Future<Uint8List> fetchAttachment(String path);
  Future<List<TicketLookupItem>> fetchStatuses();
  Future<List<TicketLookupItem>> fetchPriorities();
  Future<Map<int, String>> fetchPublicDisplayNames(List<int> userIds);
}

class TicketsRemoteDataSourceImpl implements TicketsRemoteDataSource {
  TicketsRemoteDataSourceImpl({required ApiClient apiClient})
    : _api = apiClient;

  static const _base = '/api/v1/tickets';
  static const _pageSize = 200;

  final ApiClient _api;

  @override
  Future<List<Ticket>> fetchTickets({
    String? status,
    String? priority,
    bool includeArchived = false,
  }) async {
    final tickets = <Ticket>[];
    for (var skip = 0; ; skip += _pageSize) {
      final res = await _api.get(
        _base,
        queryParameters: {
          'skip': '$skip',
          'limit': '$_pageSize',
          'include_archived': '$includeArchived',
          if (status != null && status.isNotEmpty) 'status': status,
          if (priority != null && priority.isNotEmpty) 'priority': priority,
        },
      );
      final raw = jsonDecode(res.body);
      final list = raw is List ? raw : const [];
      tickets.addAll(
        list.whereType<Map>().map(
          (e) => parseTicket(Map<String, dynamic>.from(e)),
        ),
      );
      if (list.length < _pageSize) return tickets;
    }
  }

  @override
  Future<Ticket> fetchTicket(String uuid) async {
    final res = await _api.get('$_base/$uuid');
    final raw = jsonDecode(res.body);
    return parseTicket(Map<String, dynamic>.from(raw as Map));
  }

  @override
  Future<List<TicketComment>> fetchComments(String uuid) async {
    final res = await _api.get('$_base/$uuid/comments');
    final raw = jsonDecode(res.body);
    final list = raw is List ? raw : const [];
    return list
        .whereType<Map>()
        .map((e) => parseComment(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<TicketComment> addComment(String uuid, String content) async {
    final res = await _api.post(
      '$_base/$uuid/comments',
      body: {'content': content},
    );
    final raw = jsonDecode(res.body);
    return parseComment(Map<String, dynamic>.from(raw as Map));
  }

  @override
  Future<Ticket> createTicket(CreateTicketInput input) async {
    final res = await _api.multipart(
      'POST',
      _base,
      fields: {
        'theme': input.theme,
        'description': input.description,
        'category': input.category,
        'priority': input.priority,
      },
      fileField: input.attachmentPath != null ? 'attachment' : null,
      filePath: input.attachmentPath,
      fileName: input.attachmentFileName,
    );
    final raw = jsonDecode(res.body);
    return parseTicket(Map<String, dynamic>.from(raw as Map));
  }

  @override
  Future<Ticket> updateTicket(String uuid, UpdateTicketInput input) async {
    if (input.hasAttachmentFile) {
      final fields = <String, String>{};
      if (input.theme != null) fields['theme'] = input.theme!;
      if (input.description != null) fields['description'] = input.description!;
      if (input.category != null) fields['category'] = input.category!;
      if (input.priority != null) fields['priority'] = input.priority!;
      if (input.status != null) fields['status'] = input.status!;
      if (input.clearAttachment) fields['attachment_path'] = '';

      final res = await _api.multipart(
        'PATCH',
        '$_base/$uuid',
        fields: fields,
        fileField: 'attachment',
        filePath: input.attachmentPath,
        fileName: input.attachmentFileName,
      );
      final raw = jsonDecode(res.body);
      return parseTicket(Map<String, dynamic>.from(raw as Map));
    }

    final body = <String, dynamic>{};
    if (input.theme != null) body['theme'] = input.theme;
    if (input.description != null) body['description'] = input.description;
    if (input.category != null) body['category'] = input.category;
    if (input.priority != null) body['priority'] = input.priority;
    if (input.status != null) body['status'] = input.status;
    if (input.clearAttachment) body['attachment_path'] = null;

    final res = await _api.patch('$_base/$uuid', body: body);
    final raw = jsonDecode(res.body);
    return parseTicket(Map<String, dynamic>.from(raw as Map));
  }

  Future<Ticket> _decide(
    String uuid,
    String action, [
    Map<String, dynamic>? body,
  ]) async {
    final res = await _api.post(
      '$_base/${Uri.encodeComponent(uuid)}/$action',
      body: body,
    );
    return parseTicket(Map<String, dynamic>.from(jsonDecode(res.body) as Map));
  }

  @override
  Future<Ticket> submitForApproval(String uuid, int partnerId) =>
      _decide(uuid, 'submit-approval', {'partnerUserId': partnerId});

  @override
  Future<Ticket> approve(String uuid) => _decide(uuid, 'approve');

  @override
  Future<Ticket> reject(String uuid, String comment) =>
      _decide(uuid, 'reject', {'comment': comment});

  @override
  Future<List<TicketPartner>> fetchPartners() async {
    final raw = jsonDecode((await _api.get('/api/v1/users/partners')).body);
    final items = raw is Map ? raw['items'] : raw;
    return [
      for (final row in items is List ? items : const [])
        if (row is Map) ?parseTicketPartner(Map<String, dynamic>.from(row)),
    ];
  }

  @override
  Future<Uint8List> fetchAttachment(String path) async {
    final name = path.replaceAll('\\', '/').split('/').last;
    final res = await _api.getBinary(
      '$_base/attachments/${Uri.encodeComponent(name)}',
    );
    return res.bodyBytes;
  }

  @override
  Future<List<TicketLookupItem>> fetchStatuses() async {
    final res = await _api.get('$_base/statuses');
    final raw = jsonDecode(res.body);
    final list = raw is List ? raw : const [];
    return list
        .whereType<Map>()
        .map((e) => parseLookup(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<List<TicketLookupItem>> fetchPriorities() async {
    final res = await _api.get('$_base/priorities');
    final raw = jsonDecode(res.body);
    final list = raw is List ? raw : const [];
    return list
        .whereType<Map>()
        .map((e) => parseLookup(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<Map<int, String>> fetchPublicDisplayNames(List<int> userIds) async {
    final unique = userIds.where((id) => id > 0).toSet().toList();
    if (unique.isEmpty) return {};
    final res = await _api.get(
      '/api/v1/users/public',
      queryParameters: {'ids': unique.join(','), 'include_archived': 'true'},
      allowErrorStatuses: {400, 503},
    );
    if (res.statusCode >= 400) return {};
    final raw = jsonDecode(res.body);
    final items = raw is Map && raw['items'] is List
        ? raw['items'] as List
        : const [];
    final out = <int, String>{};
    for (final item in items.whereType<Map>()) {
      final o = Map<String, dynamic>.from(item);
      final idRaw = o['id'];
      final id = idRaw is num ? idRaw.toInt() : int.tryParse('$idRaw');
      if (id == null) continue;
      final name = (o['display_name'] ?? o['displayName'] ?? o['email'] ?? '')
          .toString()
          .trim();
      if (name.isNotEmpty) out[id] = name;
    }
    return out;
  }
}
