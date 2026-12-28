import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/hidden_accounts.dart';
import '../../../core/error/exceptions.dart';
import '../../../core/network/api_client.dart';
import '../../contacts/domain/contacts_repository.dart';
import '../../time_tracking/domain/repositories/tt_admin_repositories.dart';
import '../domain/santa_models.dart';

const _base = '/api/v1/kosta-daily/secret-santa';

class SantaRepositoryImpl implements SantaRepository {
  SantaRepositoryImpl({
    required ApiClient apiClient,
    required ContactsRepository contacts,
    required TtOverviewRepository timeTracking,
    required SharedPreferences prefs,
  }) : _api = apiClient,
       _contacts = contacts,
       _timeTracking = timeTracking,
       _prefs = prefs;

  static const _hiddenKey = 'santa_name_hidden';

  final ApiClient _api;
  final ContactsRepository _contacts;
  final TtOverviewRepository _timeTracking;
  final SharedPreferences _prefs;

  Future<Map<String, Object?>> _json(Future<http.Response> request) async {
    final json = jsonDecode(utf8.decode((await request).bodyBytes));
    if (json is Map<String, Object?>) return json;
    throw const ServerException('Сервер вернул неполный ответ');
  }

  @override
  Future<SantaMine> mine() async =>
      parseSantaMine(await _json(_api.get(_base)));

  @override
  Future<String> reveal() async {
    final name = (await _json(_api.post('$_base/reveal')))['receiver'];
    if (name is String && name.trim().isNotEmpty) return name.trim();
    throw const ServerException('Сервер не вернул имя подопечного');
  }

  @override
  Future<SantaAdmin> admin() async =>
      parseSantaAdmin(await _json(_api.get('$_base/admin')));

  @override
  Future<SantaAdmin> save(SantaDraft draft) async => parseSantaAdmin(
    await _json(
      _api.put(
        '$_base/admin',
        body: {
          'title': draft.title.trim(),
          'budget': draft.budget.trim(),
          'exchangeOn': _ymd(draft.exchangeOn),
          'participants': [
            for (final person in draft.participants)
              {'userId': person.id, 'name': person.name},
          ],
        },
      ),
    ),
  );

  @override
  Future<SantaAdmin> draw() async =>
      parseSantaAdmin(await _json(_api.post('$_base/admin/draw')));

  @override
  Future<SantaAdmin> reset() async =>
      parseSantaAdmin(await _json(_api.post('$_base/admin/reset')));

  @override
  Future<List<SantaPerson>> people() async {
    Object? failure;
    Future<List<SantaPerson>> attempt(
      Future<List<SantaPerson>> Function() load,
    ) async {
      try {
        return await load();
      } catch (error) {
        failure = error;
        return const [];
      }
    }

    final lists = await Future.wait([
      attempt(
        () async => [
          for (final row in await _contacts.colleagues())
            if (!isHiddenSystemUser(email: row.email, name: row.name))
              SantaPerson(
                id: row.id,
                name: row.name.trim().isEmpty ? row.email : row.name.trim(),
                position: row.position,
              ),
        ],
      ),
      attempt(
        () async => [
          for (final row in await _timeTracking.listUsers())
            if (!row.blocked &&
                !isHiddenSystemUser(email: row.email, name: row.name))
              SantaPerson(id: row.id, name: row.label),
        ],
      ),
    ]);
    final byId = <int, SantaPerson>{};
    for (final person in lists.expand((list) => list)) {
      if (person.id > 0 && person.name.isNotEmpty) {
        byId.putIfAbsent(person.id, () => person);
      }
    }
    final error = failure;
    if (byId.isEmpty && error != null) throw error;
    return byId.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  @override
  bool get nameHidden => _prefs.getBool(_hiddenKey) ?? false;

  @override
  Future<void> setNameHidden(bool hidden) => _prefs.setBool(_hiddenKey, hidden);
}

String _ymd(DateTime? date) => date == null
    ? ''
    : '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';

String _text(Object? value) => value is String ? value.trim() : '';

int _int(Object? value) => value is num ? value.toInt() : 0;

SantaGame? _game(Object? json) => json is! Map
    ? null
    : SantaGame(
        title: _text(json['title']),
        budget: _text(json['budget']),
        exchangeOn: DateTime.tryParse(_text(json['exchangeOn'])),
        drawn: json['status'] == 'drawn',
      );

SantaMine parseSantaMine(Map<String, Object?> json) {
  final receiver = _text(json['receiver']);
  return SantaMine(
    game: _game(json['game']),
    isAdmin: json['isAdmin'] == true,
    participant: json['participant'] == true,
    receiver: json['revealed'] == true && receiver.isNotEmpty ? receiver : null,
    count: _int(json['participantCount']),
  );
}

SantaAdmin parseSantaAdmin(Map<String, Object?> json) {
  final people = json['participants'];
  return SantaAdmin(
    game: _game(json['game']),
    participants: [
      if (people is List)
        for (final row in people)
          if (row is Map && _int(row['userId']) > 0)
            SantaPerson(id: _int(row['userId']), name: _text(row['name'])),
    ],
    revealed: _int(json['revealedCount']),
  );
}
