import 'invoice_registry.dart';

abstract interface class AccountingRepository {
  Future<List<RegistryYear>> registryYears();

  Future<RegistrySheet> registrySheet(String year);

  Future<void> createRow(RegistryRow row);

  Future<void> patchRow(String id, RegistryRow changes);

  Future<void> saveClientName(List<String> invoiceIds, String name);
}
