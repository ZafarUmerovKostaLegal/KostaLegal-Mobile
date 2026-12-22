import 'package:kosta_legal/features/contacts/domain/contacts_models.dart';
import 'package:kosta_legal/features/contacts/domain/contacts_repository.dart';
import 'package:kosta_legal/features/contacts/presentation/contact_actions.dart';

const testColleagues = [
  Colleague(
    id: 7,
    name: 'Яна Петрова',
    email: 'ypetrova@example.test',
    position: 'Старший юрист',
    role: 'Сотрудник',
  ),
  Colleague(
    id: 8,
    name: 'Ёлкина Анна',
    email: 'aelkina@example.test',
    role: 'Бухгалтер',
  ),
  Colleague(id: 9, email: 'intern@example.test'),
];

const testClients = [
  ContactClient(
    id: 'alpha',
    name: 'ООО «Альфа»',
    address: 'Ташкент',
    primary: ClientPerson(
      id: 'primary',
      name: 'Сергей Волков',
      phone: '+998 (90) 123-45-67',
      email: 'volkov@alpha.test',
    ),
  ),
  ContactClient(id: 'beta', name: 'Beta Holding'),
  ContactClient(
    id: 'old',
    name: 'Архивный клиент',
    primary: ClientPerson(id: 'primary', name: 'Не показывать'),
    archived: true,
  ),
];

const testExtensions = [
  InternalExtension(id: 1, fullName: 'Рецепция', extension: '100'),
  InternalExtension(id: 2, fullName: 'Иван Петров', extension: '12'),
  InternalExtension(id: 3, fullName: 'Мария Соколова', extension: '9'),
];

class FakeContactsRepository implements ContactsRepository {
  List<Colleague> colleagueList = testColleagues;
  List<ContactClient> clientList = testClients;
  Map<String, List<ClientPerson>> peopleByClient = {
    'beta': const [
      ClientPerson(id: 'p1', name: 'Alice Brown', email: 'alice@beta.test'),
    ],
  };
  List<InternalExtension> rows = testExtensions;
  Object? failure;
  final peopleFailures = <String, Object>{};
  final calls = <String>[];

  Future<T> _run<T>(String call, T Function() body) async {
    calls.add(call);
    final error = failure;
    if (error != null) throw error;
    return body();
  }

  @override
  Future<List<Colleague>> colleagues() =>
      _run('colleagues', () => colleagueList);

  @override
  Future<List<ContactClient>> clients() => _run('clients', () => clientList);

  @override
  Future<List<ClientPerson>> clientPeople(String clientId) =>
      _run('people $clientId', () {
        final error = peopleFailures[clientId];
        if (error != null) throw error;
        return peopleByClient[clientId] ?? const [];
      });

  @override
  Future<ClientPerson> addClientPerson(
    String clientId,
    ClientPersonDraft draft,
  ) => _run(
    'add $clientId ${draft.name}',
    () => ClientPerson(
      id: 'new',
      name: draft.name.trim(),
      phone: draft.phone,
      email: draft.email,
    ),
  );

  @override
  Future<List<InternalExtension>> extensions() =>
      _run('extensions', () => rows);

  @override
  Future<InternalExtension> createExtension(
    String fullName,
    String extension,
  ) => _run(
    'create $fullName $extension',
    () => InternalExtension(id: 50, fullName: fullName, extension: extension),
  );

  @override
  Future<InternalExtension> updateExtension(
    int id,
    String fullName,
    String extension,
  ) => _run(
    'update $id $fullName $extension',
    () => InternalExtension(id: id, fullName: fullName, extension: extension),
  );

  @override
  Future<void> deleteExtension(int id) => _run('delete $id', () {});
}

class FakeContactActions extends ContactActions {
  FakeContactActions({this.opens = true, this.saves = true});

  final bool opens;
  final bool saves;
  final opened = <String>[];
  final saved = <ContactCard>[];

  @override
  Future<bool> open(Uri uri) async {
    opened.add('$uri');
    return opens;
  }

  @override
  Future<void> saveToPhone(ContactCard card) async {
    if (!saves) throw StateError('contacts');
    saved.add(card);
  }
}
