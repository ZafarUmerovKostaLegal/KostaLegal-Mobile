import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/features/tickets/data/tickets_remote_data_source.dart';
import 'package:kosta_legal/features/tickets/data/tickets_repository_impl.dart';
import 'package:kosta_legal/features/tickets/domain/entities/ticket_write.dart';

class _Api implements ApiClient {
  final gets = <(String, Map<String, String>?, Set<int>)>[];
  final multipartRequests =
      <(String, String, Map<String, String>, String?, String?, String?)>[];
  final patches = <(String, Map<String, dynamic>?)>[];
  Object? writeError;

  http.Response get _ticket => http.Response(
    jsonEncode({
      'id': 42,
      'uuid': 'u',
      'theme': 'Printer',
      'created_by_user_id': 7,
    }),
    200,
  );

  @override
  Future<http.Response> get(
    String path, {
    Map<String, String>? queryParameters,
    Set<int> allowErrorStatuses = const {},
    Duration? timeout,
  }) async {
    gets.add((path, queryParameters, allowErrorStatuses));
    if (path == '/api/v1/users/public') return http.Response('', 503);
    return http.Response('[${_ticket.body},42]', 200);
  }

  @override
  Future<http.Response> patch(String path, {Map<String, dynamic>? body}) async {
    patches.add((path, body));
    if (writeError case final error?) throw error;
    return _ticket;
  }

  @override
  Future<http.Response> multipart(
    String method,
    String path, {
    required Map<String, String> fields,
    String? fileField,
    String? filePath,
    String? fileName,
    List<ApiFile> files = const [],
    List<ApiContent> contents = const [],
    Duration timeout = const Duration(seconds: 60),
  }) async {
    multipartRequests.add((
      method,
      path,
      fields,
      fileField,
      filePath,
      fileName,
    ));
    if (writeError case final error?) throw error;
    return _ticket;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'list preserves query contract and ignores malformed list entries',
    () async {
      final api = _Api();
      final remote = TicketsRemoteDataSourceImpl(apiClient: api);
      final repo = TicketsRepositoryImpl(remote: remote);
      final items = await repo.getTickets(status: 'new', priority: 'medium');
      expect(items.single.uuid, 'u');
      final (path, query, _) = api.gets.single;
      expect(path, '/api/v1/tickets');
      expect(query, {
        'skip': '0',
        'limit': '200',
        'include_archived': 'false',
        'status': 'new',
        'priority': 'medium',
      });
      expect(await repo.resolveDisplayNames([7, -1, 7]), isEmpty);
      expect(api.gets.last.$2, {'ids': '7', 'include_archived': 'true'});
      expect(api.gets.last.$3, {400, 503});
    },
  );

  test(
    'write uses multipart for one file and JSON null to clear a file',
    () async {
      final api = _Api();
      final repo = TicketsRepositoryImpl(
        remote: TicketsRemoteDataSourceImpl(apiClient: api),
      );
      await repo.createTicket(
        const CreateTicketInput(
          theme: 'Printer',
          description: 'Jam',
          category: 'Техника',
          priority: 'medium',
          attachmentPath: 'picked.pdf',
          attachmentFileName: 'scan.pdf',
        ),
      );
      final (method, path, fields, fileField, filePath, fileName) =
          api.multipartRequests.single;
      expect(
        (method, path, fileField, filePath, fileName),
        ('POST', '/api/v1/tickets', 'attachment', 'picked.pdf', 'scan.pdf'),
      );
      expect(fields, {
        'theme': 'Printer',
        'description': 'Jam',
        'category': 'Техника',
        'priority': 'medium',
      });
      await repo.updateTicket(
        'u',
        const UpdateTicketInput(clearAttachment: true),
      );
      expect(api.patches.single.$1, '/api/v1/tickets/u');
      expect(api.patches.single.$2, {'attachment_path': null});
      await repo.updateTicket(
        'u',
        const UpdateTicketInput(theme: 'New', attachmentPath: 'next.pdf'),
      );
      expect(api.multipartRequests.last.$1, 'PATCH');
      expect(api.multipartRequests.last.$3, {'theme': 'New'});
      expect(api.multipartRequests.last.$4, 'attachment');

      api.writeError = StateError('rejected');
      await expectLater(
        repo.updateTicket('u', const UpdateTicketInput(status: 'closed')),
        throwsStateError,
      );
    },
  );
}
