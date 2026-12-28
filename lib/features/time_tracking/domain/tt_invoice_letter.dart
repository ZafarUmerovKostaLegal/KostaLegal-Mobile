import 'package:equatable/equatable.dart';

import 'entities/tt_combined_invoice.dart';
import 'entities/tt_invoice.dart';
import 'entities/tt_invoice_document.dart';
import 'tt_invoice_print.dart';

const _partners = {
  'AAA': 'Azizbek Akhmadjonov',
  'MAD': 'Maxim Dogonkin',
  'NFH': 'Nail Hassanov',
  'VBG': 'Vazgen Grigoryan',
};

const _aliases = {
  'AA': 'AAA',
  'MD': 'MAD',
  'NH': 'NFH',
  'NF': 'NFH',
  'VG': 'VBG',
  'VGB': 'VBG',
};

final _amounts = RegExp(
  r'\b([A-Z]{3})\s+(\d{1,3}(?:,\d{3})*\.\d{2}|\d+\.\d{2})\b',
);

class InvoiceSignatory extends Equatable {
  const InvoiceSignatory({required this.name, this.code = ''});

  final String name;
  final String code;

  @override
  List<Object?> get props => [name, code];
}

const defaultSignatory = InvoiceSignatory(
  name: 'Azizbek Akhmadjonov',
  code: 'AAA',
);

String _words(String text) => text
    .trim()
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceAll(RegExp('[^a-zа-я0-9]+'), ' ')
    .trim();

InvoiceSignatory invoiceSignatory({String name = '', String initials = ''}) {
  final raw = initials.trim().toUpperCase().replaceAll('.', '');
  final code = _aliases[raw] ?? raw;
  if (_partners[code] case final partner?) {
    return InvoiceSignatory(name: partner, code: code);
  }
  final key = _words(name);
  if (key.isEmpty) return defaultSignatory;
  for (final MapEntry(key: code, value: partner) in _partners.entries) {
    if (_words(partner).split(' ').every(key.contains)) {
      return InvoiceSignatory(name: partner, code: code);
    }
  }
  return InvoiceSignatory(name: name.trim());
}

InvoiceSignatory projectSignatory(
  Set<int> partners,
  Iterable<CombinedStaff> staff,
) {
  for (final person in staff) {
    if (partners.contains(person.id)) {
      return invoiceSignatory(name: person.name, initials: person.initials);
    }
  }
  return defaultSignatory;
}

class InvoiceLetter extends Equatable {
  const InvoiceLetter({
    required this.address,
    required this.date,
    required this.company,
    required this.companyAddress,
    required this.attention,
    required this.attentionTitle,
    required this.greeting,
    required this.paragraphs,
    required this.closing,
    required this.signatory,
    required this.signatoryTitle,
  });

  final List<String> address;
  final String date;
  final String company;
  final List<String> companyAddress;
  final String attention;
  final String attentionTitle;
  final String greeting;
  final List<String> paragraphs;
  final String closing;
  final InvoiceSignatory signatory;
  final String signatoryTitle;

  @override
  List<Object?> get props => [
    address,
    date,
    company,
    companyAddress,
    attention,
    attentionTitle,
    greeting,
    paragraphs,
    closing,
    signatory,
    signatoryTitle,
  ];
}

List<String> letterAddress(String raw) {
  List<String> parts(String mark) => [
    for (final part in raw.split(mark))
      if (part.trim().isNotEmpty) part.trim(),
  ];
  final lines = parts('\n');
  if (lines.length > 1) return lines;
  final pieces = parts(',');
  return pieces.length > 1 ? [pieces.first, pieces.skip(1).join(', ')] : lines;
}

String _withTotal(String text, String saved, String total) {
  final next = saved.isEmpty || saved == total
      ? text
      : text.replaceAll(saved, total);
  final code = total.split(' ').first;
  double value(String raw) =>
      double.tryParse(raw.split(' ').last.replaceAll(',', '')) ?? 0;
  return next.replaceAllMapped(_amounts, (match) {
    final drift = (value(match[0]!) - value(total)).abs();
    return match[1] == code && drift > 0 && drift <= 0.0201 ? total : match[0]!;
  });
}

InvoiceLetter invoiceLetter(
  TtInvoice invoice, {
  String clientName = '',
  String clientAddress = '',
  String contactName = '',
  InvoiceSignatory signatory = defaultSignatory,
  bool russianRecords = false,
  bool? russian,
}) {
  final document = invoice.document ?? const TtInvoiceDocument();
  final cover = document.cover;
  final ru = russian ?? document.russian ?? russianRecords;
  String text(String en, String local) => ru ? local : en;
  String own(String key, String fallback) => cover[key] ?? fallback;

  final company = clientName.trim().isEmpty
      ? 'Company Name'
      : clientName.trim();
  final contact = contactName.trim();
  final attention = own(
    'attentionName',
    contact.isEmpty
        ? text('Mr./Ms. Name Surname', 'г-н/г-жа Имя Фамилия')
        : contact,
  );
  final greeting = own('salutation', '');
  final quoted = own('quotedCompanyName', company);
  final (from, to) = invoicePeriod(invoice);
  final period = document.period.isEmpty
      ? printPeriod(from, to, russian: ru)
      : document.period;
  final total = printMoney(invoice.total, invoice.currency);
  final saved = _partners.containsKey(cover['signatoryInitials'])
      ? cover['signatoryInitials']!
      : '';
  final name = own('signatoryName', signatory.name);
  final address = document.address.isEmpty
      ? letterAddress(clientAddress)
      : document.address;

  return InvoiceLetter(
    address: ru
        ? const ['Узбекистан, г. Ташкент, 100011,', 'улица Анхор буйи, 18']
        : const [firmAddress],
    date: own('letterDateDisplay', longDate(invoice.issueDate, russian: ru)),
    company: own('recipientCompany', company),
    companyAddress: address.isEmpty
        ? [text('Full address', 'Полный адрес')]
        : address,
    attention: '${text('Attention', 'Вниманию')}: $attention',
    attentionTitle: own('attentionTitle', text('Position', 'Должность')),
    greeting:
        '${greeting.isEmpty ? text('Dear', 'Уважаемый(ая)') : greeting} '
        '$attention,',
    paragraphs: [
      own(
        'introParagraphOverride',
        text(
          'It is our pleasure to provide legal assistance to «$quoted» in '
              'connection with its activities in Uzbekistan.',
          'Мы рады оказать юридическую помощь «$quoted» в связи с её '
              'деятельностью в Узбекистане.',
        ),
      ),
      if (cover['invoiceParagraphOverride'] case final paragraph?)
        _withTotal(paragraph, own('totalFormatted', ''), total)
      else
        text(
          'Herewith, we are sending the report or/and with the invoice on '
              'legal services rendered in $period for the total amount of '
              '$total.',
          'Настоящим направляем отчёт и/или счёт за юридические услуги, '
              'оказанные в $period, на общую сумму $total.',
        ),
    ],
    closing: text('Kind regards,', 'С уважением,'),
    signatory: InvoiceSignatory(
      name: name,
      code: cover.containsKey('signatoryInitials')
          ? (saved.isEmpty ? invoiceSignatory(name: name).code : saved)
          : signatory.code,
    ),
    signatoryTitle: own('signatoryTitle', text('Partner', 'Партнёр')),
  );
}
