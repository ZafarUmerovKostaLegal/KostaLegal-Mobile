import 'package:equatable/equatable.dart';

enum FirmBankField {
  title('Название варианта', 'Например: RUB · Orient Finans', 255),
  recipientName('Получатель', 'KOSTA LEGAL LF', 500),
  legalAddress('Юридический адрес', 'Индекс, город, улица, дом', 1000),
  tin('ИНН', '', 64),
  oked('ОКЭД', '', 64),
  accountNumber('Номер счёта / Р/с', '', 128),
  correspondentBank('Банк корреспондент', '', 500),
  correspondentAccount('Счёт корреспондента', '', 128),
  correspondentBik('БИК', '', 64),
  bankName('Банк получателя', '', 500),
  bankAddress('Адрес банка', '', 1000),
  bankCode('МФО / код банка', '', 64),
  swift('SWIFT', '', 64);

  const FirmBankField(this.label, this.hint, this.maxLength);

  final String label;
  final String hint;
  final int maxLength;
}

class FirmBank extends Equatable {
  const FirmBank({
    this.id = '',
    this.isDefault = false,
    this.currency = 'EUR',
    this.values = const {},
  });

  final String id;
  final bool isDefault;
  final String currency;
  final Map<FirmBankField, String> values;

  String operator [](FirmBankField field) => values[field] ?? '';

  bool get hasAccount =>
      this[FirmBankField.bankName].isNotEmpty ||
      this[FirmBankField.accountNumber].isNotEmpty;

  String get label {
    final title = this[FirmBankField.title];
    if (title.isNotEmpty) return title;
    final parts = [
      this[FirmBankField.bankName],
      currency,
    ].where((part) => part.isNotEmpty);
    return parts.isEmpty ? 'Без названия' : parts.join(' · ');
  }

  @override
  List<Object?> get props => [id, isDefault, currency, values];
}

FirmBank? firmBankFor(String currency, Iterable<FirmBank> banks) {
  final code = currency.trim().toUpperCase();
  final same = banks.where((bank) => bank.currency == code);
  return same.where((bank) => bank.isDefault).firstOrNull ??
      same.firstOrNull ??
      banks.where((bank) => bank.isDefault).firstOrNull ??
      banks.firstOrNull;
}
