import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kosta_legal/core/error/exceptions.dart';
import 'package:kosta_legal/core/network/api_client.dart';
import 'package:kosta_legal/core/network/session_token_access.dart';
import 'package:kosta_legal/features/contacts/data/contacts_repository_impl.dart';
import 'package:kosta_legal/features/contacts/domain/contacts_logic.dart';
import 'package:kosta_legal/features/contacts/domain/contacts_models.dart';
import 'package:kosta_legal/features/contacts/presentation/bloc/contacts_cubit.dart';
import 'package:kosta_legal/features/contacts/presentation/bloc/internal_extensions_cubit.dart';

import 'contacts_test_support.dart';

class _Tokens implements SessionTokenAccess {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  Future<void> deleteAccessToken() async {}
}

class _SlowRepository extends FakeContactsRepository {
  final gate = Completer<void>();

  @override
  Future<List<ClientPerson>> clientPeople(String clientId) async {
    await gate.future;
    return super.clientPeople(clientId);
  }
}

void main() {
  group('logic', () {
    test('initials take one or two words', () {
      expect(contactInitials('  '), '?');
      expect(contactInitials('мадина'), 'МА');
      expect(contactInitials('Я'), 'Я');
      expect(contactInitials('Иван  Петров Сидоров'), 'ИП');
    });

    test('avatar hue is stable and within the circle', () {
      final long = 'Очень длинное имя сотрудника' * 10;
      expect(contactHue(long), contactHue(long));
      expect(contactHue(long), inInclusiveRange(0, 359));
    });

    test('phone and mail links are cleaned', () {
      expect('${phoneUri(' +998 (90) 123-45-67 ')}', 'tel:+998901234567');
      expect('${phoneUri('90 123 45 67')}', 'tel:901234567');
      expect(phoneUri('+'), isNull);
      expect(phoneUri('нет'), isNull);
      expect('${mailUri(' a+b@x.uz ')}', 'mailto:a+b@x.uz');
      expect(mailUri(' '), isNull);
    });

    test('colleagues become sorted cards', () {
      final cards = colleagueCards(testColleagues);
      expect(cards.map((c) => c.name), [
        'intern@example.test',
        'Ёлкина Анна',
        'Яна Петрова',
      ]);
      expect(cards[1].subtitle, 'Бухгалтер');
      expect(cards[2].subtitle, 'Старший юрист');
    });

    test('client people are flattened without archived clients', () {
      final cards = clientCards([
        testClients[0].withExtra(const [
          ClientPerson(id: 'e1', name: 'Алла'),
          ClientPerson(id: 'e2', name: '  '),
        ]),
        testClients[2],
      ]);
      expect(cards.map((c) => (c.id, c.name, c.subtitle, c.isPrimary)), [
        ('client-alpha-e1', 'Алла', 'ООО «Альфа»', false),
        ('client-alpha-primary', 'Сергей Волков', 'ООО «Альфа»', true),
      ]);
    });

    test('search looks at words in any order and at phone digits', () {
      final cards = clientCards(testClients);
      for (final query in [
        'альфа волков',
        '90123',
        '+998 90 1234567',
        'VOLKOV@',
        ' ',
      ]) {
        expect(searchContactCards(cards, query), hasLength(1), reason: query);
      }
      expect(searchContactCards(cards, 'бета'), isEmpty);
      expect(
        searchContactCards(colleagueCards(testColleagues), 'елкина'),
        hasLength(1),
      );
    });

    test('clients for the picker skip the archive', () {
      expect(searchContactClients(testClients, '').map((c) => c.id), [
        'beta',
        'alpha',
      ]);
      expect(searchContactClients(testClients, 'ташкент').single.id, 'alpha');
    });

    test('extensions are sorted as numbers', () {
      expect(visibleExtensions(testExtensions, '').map((r) => r.extension), [
        '9',
        '12',
        '100',
      ]);
      expect(visibleExtensions(testExtensions, '10').single.id, 1);
      expect(visibleExtensions(testExtensions, 'петров').single.id, 2);
    });

    test('drafts are validated', () {
      expect(clientPersonError(clientId: null, name: 'А'), isNotNull);
      expect(clientPersonError(clientId: 'a', name: ' '), isNotNull);
      expect(clientPersonError(clientId: 'a', name: 'А'), isNull);
      expect(extensionError(fullName: ' ', extension: '1'), isNotNull);
      expect(extensionError(fullName: 'А', extension: ' '), isNotNull);
      expect(extensionError(fullName: 'А', extension: '1'), isNull);
    });
  });

  group('repository', () {
    late List<http.Request> requests;

    ContactsRepositoryImpl build(
      http.Response Function(http.Request request) reply,
    ) {
      requests = [];
      return ContactsRepositoryImpl(
        apiClient: ApiClient(
          sessionTokens: _Tokens(),
          gatewayBase: () => 'https://gateway.test',
          httpClient: MockClient((request) async {
            requests.add(request);
            return reply(request);
          }),
        ),
      );
    }

    http.Response json(Object? body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: const {'content-type': 'application/json'},
    );

    test('reads colleagues in both spellings', () async {
      final rows = await build(
        (_) => json([
          {'id': 1, 'email': 'a@x', 'display_name': 'Анна', 'position': null},
          {'id': 2, 'email': 'b@x', 'displayName': 'Борис', 'isBlocked': true},
          {'id': 'x'},
        ]),
      ).colleagues();
      expect(requests.single.url.path, '/api/v1/contacts/colleagues');
      expect(rows.single.name, 'Анна');
      expect(rows.single.picture, isNull);
    });

    test('walks through all pages of clients', () async {
      Map<String, Object?> client(int i) => {
        'id': 'c$i',
        'name': 'Клиент $i',
        'contactName': i == 0 ? 'Яков' : null,
        'contactPhone': '+998',
        'extraContacts': <Object>[],
      };
      final rows = await build((request) {
        final offset = int.parse(request.url.queryParameters['offset']!);
        return json({
          'items': [
            for (var i = offset; i < offset + 500 && i < 501; i++) client(i),
          ],
          'total': 501,
        });
      }).clients();
      expect(requests, hasLength(2));
      expect(rows, hasLength(501));
      expect(rows.first.primary!.name, 'Яков');
      expect(rows.last.primary, isNull);
    });

    test('adds a person with empty fields as null', () async {
      final person = await build(
        (_) => json({'id': 'p', 'name': 'Алла', 'phone': null}),
      ).addClientPerson('a/b', const ClientPersonDraft(name: ' Алла '));
      expect(
        requests.single.url.toString(),
        endsWith('/contacts/clients/a%2Fb/contacts'),
      );
      expect(jsonDecode(requests.single.body), {
        'name': 'Алла',
        'phone': null,
        'email': null,
      });
      expect(person.id, 'p');
    });

    test('manages internal extensions', () async {
      final repository = build(
        (request) => request.method == 'DELETE'
            ? http.Response('', 204)
            : request.method == 'GET'
            ? json([
                {'id': 5, 'full_name': ' Рецепция ', 'extension': ' 11 '},
                {'id': 0, 'full_name': 'X', 'extension': '1'},
              ])
            : json({'id': 5, 'full_name': 'ИТ', 'extension': '22'}),
      );
      expect(await repository.extensions(), const [
        InternalExtension(id: 5, fullName: 'Рецепция', extension: '11'),
      ]);
      await repository.createExtension(' ИТ ', ' 22 ');
      await repository.updateExtension(5, 'ИТ', '22');
      await repository.deleteExtension(5);
      expect(requests.map((r) => r.method), ['GET', 'POST', 'PATCH', 'DELETE']);
      expect(jsonDecode(requests[1].body), {
        'fullName': 'ИТ',
        'extension': '22',
      });
      expect(requests.last.url.path, endsWith('/internal-extensions/5'));
    });

    test('explains an unavailable service and keeps other reasons', () async {
      await expectLater(
        build(
          (_) => json({'detail': 'Contacts service unavailable'}, 503),
        ).colleagues(),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            'Сервис контактов временно недоступен',
          ),
        ),
      );
      await expectLater(
        build(
          (_) => json({'detail': 'Такой внутренний номер уже есть'}, 409),
        ).createExtension('А', '1'),
        throwsA(
          isA<ServerException>().having(
            (e) => e.message,
            'message',
            'Такой внутренний номер уже есть',
          ),
        ),
      );
    });
  });

  group('contacts cubit', () {
    late FakeContactsRepository repository;

    setUp(() => repository = FakeContactsRepository());

    ContactsCubit build({
      FakeContactsRepository? source,
      bool canSeeClients = true,
    }) {
      final cubit = ContactsCubit(
        repository: source ?? repository,
        access: ContactsAccess(
          userId: 7,
          canSeeClients: canSeeClients,
          canManageClients: true,
        ),
      );
      addTearDown(cubit.close);
      return cubit;
    }

    test('clients are requested once and only with access', () async {
      final viewer = build(canSeeClients: false);
      await viewer.openClients();
      expect(repository.calls, isEmpty);

      final cubit = build();
      await cubit.openClients();
      await cubit.openClients();
      expect(repository.calls.where((c) => c == 'clients'), hasLength(1));
    });

    test('shows primary contacts first and adds the rest later', () async {
      final source = _SlowRepository();
      final cubit = build(source: source);
      final loading = cubit.openClients();
      await pumpEventQueue();
      expect(cubit.state.clients.cards.single.name, 'Сергей Волков');
      expect(cubit.state.loadingPeople, isTrue);

      source.gate.complete();
      await loading;
      expect(cubit.state.clients.cards.map((c) => c.name), [
        'Alice Brown',
        'Сергей Волков',
      ]);
      expect(cubit.state.loadingPeople, isFalse);
      expect(source.calls, isNot(contains('people old')));
    });

    test('one failed client does not hide the others', () async {
      repository.peopleFailures['alpha'] = const ServerException('500');
      final cubit = build();
      await cubit.openClients();
      expect(cubit.state.clients.cards, hasLength(2));
      expect(cubit.state.peopleIncomplete, isTrue);

      repository.peopleFailures.clear();
      await cubit.loadClients();
      expect(cubit.state.peopleIncomplete, isFalse);
    });

    test('a lost connection stops the remaining requests', () async {
      repository.clientList = [
        for (var i = 0; i < 60; i++) ContactClient(id: 'c$i', name: 'К$i'),
      ];
      for (var i = 0; i < 60; i++) {
        repository.peopleFailures['c$i'] = const NetworkException();
      }
      final cubit = build();
      await cubit.openClients();
      expect(
        repository.calls.where((c) => c.startsWith('people')).length,
        lessThan(10),
      );
      expect(cubit.state.peopleIncomplete, isTrue);
    });

    test('an added person appears without a reload', () async {
      final cubit = build();
      await cubit.openClients();
      final error = await cubit.addPerson(
        'alpha',
        const ClientPersonDraft(name: 'Новый человек', phone: '1'),
      );
      expect(error, isNull);
      expect(
        cubit.state.clients.cards.map((c) => c.name),
        contains('Новый человек'),
      );
      expect(repository.calls.where((c) => c == 'clients'), hasLength(1));

      repository.failure = const ServerException('Нет прав');
      expect(
        await cubit.addPerson('alpha', const ClientPersonDraft(name: 'X')),
        'Нет прав',
      );
    });

    test('a failed refresh keeps the shown colleagues', () async {
      final cubit = build();
      await cubit.loadColleagues();
      repository.failure = const NetworkException();
      await cubit.loadColleagues();
      expect(cubit.state.colleagues.cards, hasLength(3));
      expect(cubit.state.colleagues.error, 'Нет подключения к сети');
      expect(cubit.state.colleagues.loading, isFalse);
    });
  });

  group('extensions cubit', () {
    test('creates, changes and deletes rows in place', () async {
      final repository = FakeContactsRepository();
      final cubit = InternalExtensionsCubit(
        repository: repository,
        canManage: true,
      );
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.rows, hasLength(3));

      expect(await cubit.save('Новый', '77'), isNull);
      expect(await cubit.save('Иван П.', '13', id: 2), isNull);
      expect(await cubit.delete(1), isNull);
      expect(cubit.state.rows.map((r) => (r.id, r.extension)).toSet(), {
        (2, '13'),
        (3, '9'),
        (50, '77'),
      });

      repository.failure = const ServerException('Номер занят');
      expect(await cubit.save('X', '9'), 'Номер занят');
      expect(await cubit.delete(3), 'Номер занят');
      await cubit.load();
      expect(cubit.state.rows, hasLength(3));
      expect(cubit.state.error, 'Номер занят');
    });
  });
}
