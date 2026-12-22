import 'contacts_models.dart';

abstract class ContactsRepository {
  Future<List<Colleague>> colleagues();
  Future<List<ContactClient>> clients();
  Future<List<ClientPerson>> clientPeople(String clientId);
  Future<ClientPerson> addClientPerson(
    String clientId,
    ClientPersonDraft draft,
  );

  Future<List<InternalExtension>> extensions();
  Future<InternalExtension> createExtension(String fullName, String extension);
  Future<InternalExtension> updateExtension(
    int id,
    String fullName,
    String extension,
  );
  Future<void> deleteExtension(int id);
}
