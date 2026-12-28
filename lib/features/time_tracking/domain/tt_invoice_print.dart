import 'entities/tt_firm_bank.dart';
import 'entities/tt_invoice.dart';
import 'entities/tt_invoice_document.dart';
import 'tt_invoice_logic.dart';
import 'tt_report_period.dart';

typedef PrintRow = ({String label, String value});

class InvoicePageText {
  const InvoicePageText({
    required this.firmName,
    required this.firmLines,
    required this.number,
    required this.date,
    required this.billTo,
    required this.company,
    required this.addressLabel,
    required this.address,
    required this.payerBank,
    required this.caseTitle,
    required this.caseLine,
    required this.itemHead,
    required this.descriptionHead,
    required this.totalHead,
    required this.services,
    required this.totals,
    required this.due,
    required this.thanks,
    required this.disclaimer,
  });

  final String firmName;
  final List<String> firmLines;
  final String number;
  final String date;
  final String billTo;
  final String company;
  final String addressLabel;
  final List<String> address;
  final List<PrintRow> payerBank;
  final String caseTitle;
  final String caseLine;
  final String itemHead;
  final String descriptionHead;
  final String totalHead;
  final List<InvoiceServiceLine> services;
  final List<PrintRow> totals;
  final PrintRow due;
  final String thanks;
  final String disclaimer;
}

const firmAddress = '18 Anhor Buyi Street, 100011, Tashkent, Uzbekistan';

const firmPhone = 'tel.: +998 71 209 02 40';
const firmEmail = 'info@kostalegal.com';
const firmWeb = 'www.kostalegal.com';

const letterheadLines = [
  '18 Anhor Buyi Street',
  '100011, Tashkent, Uzbekistan',
  firmPhone,
  firmEmail,
  firmWeb,
];

const _enMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const _ruMonths = [
  'январь',
  'февраль',
  'март',
  'апрель',
  'май',
  'июнь',
  'июль',
  'август',
  'сентябрь',
  'октябрь',
  'ноябрь',
  'декабрь',
];

const _ruMonthsOf = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

const _ruMonthsIn = [
  'январе',
  'феврале',
  'марте',
  'апреле',
  'мае',
  'июне',
  'июле',
  'августе',
  'сентябре',
  'октябре',
  'ноябре',
  'декабре',
];

String groupThousands(String digits, String separator) =>
    digits.replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), separator);

String printMoney(double amount, String currency) {
  final [whole, cents] = amount.abs().toStringAsFixed(2).split('.');
  final sign = amount <= -0.005 ? '−' : '';
  return '$sign${currency.isEmpty ? 'USD' : currency} '
      '${groupThousands(whole, ',')}.$cents';
}

String longDate(String iso, {required bool russian}) {
  final date = ttParseIsoDate(iso);
  if (date == null) return '—';
  return russian
      ? '${date.day} ${_ruMonthsOf[date.month - 1]} ${date.year} г.'
      : '${_enMonths[date.month - 1]} ${date.day}, ${date.year}';
}

String printDate(String iso, {required bool russian}) =>
    longDate(iso, russian: russian).toUpperCase();

int printMonthNumber(String word) {
  final name = word.toLowerCase();
  for (final names in [_enMonths, _ruMonthsOf, _ruMonthsIn, _ruMonths]) {
    final at = names.indexWhere((month) => month.toLowerCase() == name);
    if (at >= 0) return at + 1;
  }
  return 0;
}

String _joined(List<String> items, String word) => items.length < 2
    ? items.join()
    : '${items.take(items.length - 1).join(', ')} $word ${items.last}';

String printPeriod(String from, String to, {required bool russian}) {
  final a = ttParseIsoDate(from);
  final b = ttParseIsoDate(to);
  final first = a ?? b;
  final last = b ?? a;
  if (first == null || last == null) return '';
  final months = <DateTime>[];
  for (
    var month = DateTime(first.year, first.month);
    !month.isAfter(last) && months.length < 24;
    month = DateTime(month.year, month.month + 1)
  ) {
    months.add(month);
  }
  return printMonths(months, russian: russian);
}

String printMonths(List<DateTime> months, {required bool russian}) {
  if (months.isEmpty) return '';
  final names = russian ? _ruMonthsIn : _enMonths;
  final word = russian ? 'и' : 'and';
  final suffix = russian ? ' года' : '';
  if (months.first.year == months.last.year) {
    final list = _joined([for (final m in months) names[m.month - 1]], word);
    return '$list ${months.last.year}$suffix';
  }
  return _joined([
    for (final m in months) '${names[m.month - 1]} ${m.year}$suffix',
  ], word);
}

(String, String) invoicePeriod(TtInvoice invoice) {
  final days = [
    for (final line in invoice.lines)
      if (ttParseIsoDate(line.workDate) != null) line.workDate,
  ]..sort();
  if (days.isNotEmpty) return (days.first, days.last);
  final issued = invoice.issueDate;
  return (
    invoice.periodFrom.isEmpty ? issued : invoice.periodFrom,
    invoice.periodTo.isEmpty ? issued : invoice.periodTo,
  );
}

List<String> _addressLines(String raw) => [
  for (final line in raw.split('\n'))
    if (line.trim().isNotEmpty) line.trim(),
];

InvoicePageText invoicePageText(
  TtInvoice invoice, {
  String clientName = '',
  String clientAddress = '',
  String projectName = '',
  bool russianRecords = false,
  bool? russian,
  FirmBank? bank,
}) {
  final document = invoice.document ?? const TtInvoiceDocument();
  final ru = russian ?? document.russian ?? russianRecords;
  final saved = document.legal;
  final ownBank = savesOwnBank(document);
  String text(String en, String local) => ru ? local : en;
  String own(String key, String fallback) => saved[key] ?? fallback;

  final currency = invoice.currency.isEmpty ? 'USD' : invoice.currency;
  final expenses = ttRoundMoney(
    invoice.lines
        .where((line) => line.kind == TtInvoiceLineKind.expense)
        .fold(0, (sum, line) => sum + line.total),
  );
  final services = printMoney(
    ttRoundMoney(invoice.total - expenses - invoice.taxAmount),
    currency,
  );

  String firm(FirmBankField field) =>
      ownBank ? saved[field.name] ?? '' : bank?[field] ?? '';
  final account = (ownBank ? saved['accountCurrency'] : bank?.currency) ?? '';
  final code = account.isEmpty ? currency : account.toUpperCase();
  final rub = code == 'RUB';
  final firmRows = <(FirmBankField, String)>[
    (FirmBankField.recipientName, text('Beneficiary', 'Получатель')),
    (FirmBankField.legalAddress, text('Legal address', 'Юридический адрес')),
    (FirmBankField.tin, text('TIN', 'ИНН')),
    (FirmBankField.oked, text('OKED', 'ОКЭД')),
    (
      FirmBankField.correspondentBank,
      text('Correspondent bank', 'Банк корреспондент'),
    ),
    (
      FirmBankField.correspondentAccount,
      rub
          ? text('Account', 'Счёт')
          : text('Corr. ACC ($code)', 'Корр. счёт ($code)'),
    ),
    (FirmBankField.correspondentBik, text('BIC', 'БИК')),
    (FirmBankField.bankName, text('Bank', 'Основной банк получателя')),
    (FirmBankField.bankAddress, text('Bank address', 'Адрес банка')),
    (FirmBankField.bankCode, text('Bank code', 'МФО')),
    (
      FirmBankField.accountNumber,
      rub
          ? text('Settlement account (RUB)', 'Р/с (руб.)')
          : text('AC ($code)', 'Счёт ($code)'),
    ),
    (FirmBankField.swift, 'SWIFT'),
  ];
  final extended = [
    FirmBankField.recipientName,
    FirmBankField.oked,
    FirmBankField.correspondentBik,
  ].any((field) => firm(field).isNotEmpty);
  final legalAddress = firm(FirmBankField.legalAddress);

  final (from, to) = invoicePeriod(invoice);
  final period = document.period.isEmpty
      ? printPeriod(from, to, russian: ru)
      : document.period;
  final description = own(
    'serviceDescriptionLine',
    text(
      'Legal services rendered in $period',
      'Юридические услуги, оказанные в $period',
    ),
  );
  final date = document.manual ? own('issueDateDisplay', '') : '';
  final due = own('dueDateDisplay', '');

  return InvoicePageText(
    firmName: extended ? '' : 'KOSTA LEGAL LF',
    firmLines: [
      if (!extended)
        own('firmAddress', legalAddress.isEmpty ? firmAddress : legalAddress),
      for (final (field, label) in firmRows)
        if (firm(field).isNotEmpty) '$label: ${firm(field)}',
    ],
    number:
        text('INVOICE No. ', 'СЧЁТ № ') +
        own('invoiceNumber', invoice.number.isEmpty ? '—' : invoice.number),
    date: date.isEmpty
        ? printDate(invoice.issueDate, russian: ru)
        : date.toUpperCase(),
    billTo: text('Bill to', 'Плательщик'),
    company: document.company.isEmpty ? clientName : document.company,
    addressLabel: text('Address', 'Адрес'),
    address: document.address.isEmpty
        ? _addressLines(clientAddress)
        : document.address,
    payerBank: [
      for (final (key, label) in [
        ('billToBankName', text('Bank', 'Банк')),
        ('billToAccountNumber', text('Account', 'Р/с')),
        (
          'billToCorrespondentAccount',
          text('Correspondent account', 'Корреспондентский счет'),
        ),
        ('billToBik', text('BIC', 'БИК')),
        ('billToSwift', 'SWIFT'),
      ])
        if (saved[key] case final value? when value != '—')
          (label: label, value: value),
    ],
    caseTitle: text('Case details', 'Детали дела'),
    caseLine: own(
      'caseDetailLine',
      projectName.isEmpty
          ? text('Legal services', 'Юридические услуги')
          : projectName,
    ),
    itemHead: text('NO.', '№'),
    descriptionHead: text('DESCRIPTION', 'ОПИСАНИЕ'),
    totalHead: text('TOTAL', 'ИТОГО'),
    services: document.services.isEmpty
        ? [InvoiceServiceLine(description, services)]
        : [
            for (final line in document.services)
              InvoiceServiceLine(
                line.description,
                line.amount.isEmpty && document.services.length == 1
                    ? services
                    : line.amount,
              ),
          ],
    totals: [
      (label: text('SUBTOTAL', 'ИТОГО'), value: services),
      (
        label: text('VAT', 'НДС'),
        value: printMoney(invoice.taxAmount, currency),
      ),
      (
        label: own(
          'extraExpensesLabel',
          text('EXTRA EXPENSES', 'ДОПОЛНИТЕЛЬНЫЕ РАСХОДЫ'),
        ),
        value: printMoney(expenses, currency),
      ),
    ],
    due: (
      label:
          '${text('TOTAL DUE BY', 'ИТОГО К ОПЛАТЕ ДО')} '
          '${due.isEmpty ? printDate(invoice.dueDate.isEmpty ? invoice.issueDate : invoice.dueDate, russian: ru) : due.toUpperCase()}',
      value: printMoney(invoice.total, currency),
    ),
    thanks: own(
      'thanksLine',
      text('Thank you for your business!', 'Благодарим за сотрудничество!'),
    ),
    disclaimer: document.withoutDisclaimer
        ? ''
        : own(
            'paymentDisclaimer',
            text(
              'The payment under this invoice shall constitute the due '
                  'acceptance of the Services by the Client. Perfection of a '
                  'separate document on acceptance of the Services is not '
                  'required.',
              'Оплата по настоящему счёту означает надлежащее принятие Услуг '
                  'Клиентом. Отдельный акт приёмки Услуг не требуется.',
            ),
          ),
  );
}

bool savesOwnBank(TtInvoiceDocument? document) =>
    document != null &&
    [
      FirmBankField.bankName,
      FirmBankField.accountNumber,
      FirmBankField.recipientName,
    ].any((field) => (document.legal[field.name] ?? '').isNotEmpty);
