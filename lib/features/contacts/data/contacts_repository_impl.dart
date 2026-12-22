import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../domain/contacts_models.dart';
import '../domain/contacts_repository.dart';
import 'contacts_parsers.dart';

const _base = '/api/v1/contacts';
const _clients = '$_base/clients';
const _extensions = '$_base/internal-extensions';
const _pageSize = 500;

class ContactsRepositoryImpl implements ContactsRepository {
  ContactsRepositoryImpl({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<http.Response> _call(Future<http.Response> request) async {
    try {
      return await request;
    } on ServerException catch (e) {
      throw e.message.contains('Contacts service unavailable')
          ? const ServerException('Сервис контактов временно недоступен')
          : e;
    }
  }

  Future<Object?> _json(Future<http.Response> request) async {
    final body = utf8.decode((await _call(request)).bodyBytes);
    return body.trim().isEmpty ? null : jsonDecode(body);
  }

  String _people(String clientId) =>
      '$_clients/${Uri.encodeComponent(clientId)}/contacts';

  @override
  Future<List<Colleague>> colleagues() async =>
      parseColleagues(await _json(_api.get('$_base/colleagues')));

  @override
  Future<List<ContactClient>> clients() async {
    final all = <ContactClient>[];
    var offset = 0;
    while (true) {
      final page = parseClientsPage(
        await _json(
          _api.get(
            _clients,
            queryParameters: {'limit': '$_pageSize', 'offset': '$offset'},
          ),
        ),
      );
      all.addAll(page.items);
      offset += page.received;
      final total = page.total;
      if (page.received < _pageSize || (total != null && offset >= total)) {
        return all;
      }
    }
  }

  @override
  Future<List<ClientPerson>> clientPeople(String clientId) async =>
      parseClientPeople(await _json(_api.get(_people(clientId))));

  @override
  Future<ClientPerson> addClientPerson(
    String clientId,
    ClientPersonDraft draft,
  ) async {
    final phone = draft.phone.trim();
    final email = draft.email.trim();
    return parseClientPerson(
          await _json(
            _api.post(
              _people(clientId),
              body: {
                'name': draft.name.trim(),
                'phone': phone.isEmpty ? null : phone,
                'email': email.isEmpty ? null : email,
              },
            ),
          ),
        ) ??
        (throw const ServerException('Сервер не вернул контакт'));
  }

  Future<InternalExtension> _extension(Future<http.Response> request) async =>
      parseInternalExtension(await _json(request)) ??
      (throw const ServerException('Сервер не вернул контакт'));

  @override
  Future<List<InternalExtension>> extensions() async =>
      parseInternalExtensions(await _json(_api.get(_extensions)));

  @override
  Future<InternalExtension> createExtension(
    String fullName,
    String extension,
  ) => _extension(
    _api.post(
      _extensions,
      body: {'fullName': fullName.trim(), 'extension': extension.trim()},
    ),
  );

  @override
  Future<InternalExtension> updateExtension(
    int id,
    String fullName,
    String extension,
  ) => _extension(
    _api.patch(
      '$_extensions/$id',
      body: {'fullName': fullName.trim(), 'extension': extension.trim()},
    ),
  );

  @override
  Future<void> deleteExtension(int id) =>
      _call(_api.delete('$_extensions/$id'));
}
