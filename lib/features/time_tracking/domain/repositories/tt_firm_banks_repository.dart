import '../entities/tt_firm_bank.dart';

abstract interface class TtFirmBanksRepository {
  Future<List<FirmBank>> list();

  Future<void> save(FirmBank bank);

  Future<void> setDefault(String id);

  Future<void> delete(String id);
}
