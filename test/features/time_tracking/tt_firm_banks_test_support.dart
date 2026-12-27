import 'package:kosta_legal/features/time_tracking/domain/entities/tt_firm_bank.dart';
import 'package:kosta_legal/features/time_tracking/domain/repositories/tt_firm_banks_repository.dart';

const euroBank = FirmBank(
  id: 'eur',
  isDefault: true,
  values: {
    FirmBankField.title: 'EUR · Основной',
    FirmBankField.recipientName: 'KOSTA LEGAL LF',
    FirmBankField.bankName: 'Kapital Bank',
    FirmBankField.accountNumber: '2020 8000 1234',
    FirmBankField.swift: 'KLEGEU22',
  },
);

const rubBank = FirmBank(
  id: 'rub',
  currency: 'RUB',
  values: {
    FirmBankField.title: 'RUB · Orient',
    FirmBankField.bankName: 'Orient Finans',
    FirmBankField.accountNumber: '4070 1000 5678',
  },
);

class FakeFirmBanks implements TtFirmBanksRepository {
  FakeFirmBanks([List<FirmBank>? banks]) : banks = banks ?? [euroBank, rubBank];

  List<FirmBank> banks;
  Object? error;
  final saved = <FirmBank>[];
  final calls = <String>[];

  void _check() {
    if (error case final problem?) throw problem;
  }

  @override
  Future<List<FirmBank>> list() async {
    _check();
    return banks;
  }

  @override
  Future<void> save(FirmBank bank) async {
    _check();
    saved.add(bank);
  }

  @override
  Future<void> setDefault(String id) async {
    _check();
    calls.add('default $id');
    banks = [
      for (final bank in banks)
        FirmBank(
          id: bank.id,
          isDefault: bank.id == id,
          currency: bank.currency,
          values: bank.values,
        ),
    ];
  }

  @override
  Future<void> delete(String id) async {
    _check();
    calls.add('delete $id');
    banks = [...banks]..removeWhere((bank) => bank.id == id);
  }
}
