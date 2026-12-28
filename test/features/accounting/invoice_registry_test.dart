import 'package:flutter_test/flutter_test.dart';
import 'package:kosta_legal/features/accounting/domain/invoice_registry.dart';

const _rows = <RegistryRow>[
  {
    'id': '1',
    'seqNo': '41',
    'billedTo': 'Masdar Clean Energy',
    'currency': 'USD',
    'amount': '12500',
    'details': 'Сопровождение сделки',
    'partner': 'AAA',
    'issueDate': '02.12.2026',
    'clientNumber': 'KL-2026-041',
    'statusNote': 'Выставлен',
  },
  {
    'id': '2',
    'seqNo': '40',
    'billedTo': 'ACWA Power',
    'currency': 'EUR',
    'amount': '8 400,00',
    'details': 'Due diligence',
    'partner': 'VGB',
    'issueDate': '28.11.2026',
    'clientNumber': 'KL-2026-040',
    'statusNote': 'оплачен клиентом',
  },
  {
    'id': '3',
    'seqNo': '39',
    'billedTo': 'masdar clean energy',
    'currency': 'USD',
    'amount': '3200',
    'details': 'Устав',
    'partner': 'AAA',
    'issueDate': '14.10.2026',
    'clientNumber': 'KL-2026-039',
    'statusNote': '',
  },
  {
    'id': '4',
    'seqNo': '38',
    'billedTo': 'Без даты',
    'currency': 'UZS',
    'amount': '—',
    'partner': 'NFH',
    'issueDate': 'не указана',
    'statusNote': 'Черновик',
  },
];

const _keys = ['seqNo', 'billedTo', 'details', 'clientNumber'];

List<String> _ids(List<RegistryRow> rows) => [for (final r in rows) r['id']!];

void main() {
  group('несколько партнёров в счёте', () {
    test('сумма делится до цента', () {
      expect(
        splitRegistryMoney({
          'partner': 'AAA, NFH, VBG',
        }, '100').map((part) => (part.partner, part.amount)),
        [('AAA', 33.34), ('NFH', 33.33), ('VBG', 33.33)],
      );
      expect(
        splitRegistryMoney({
          'partner': 'AAA, NFH',
          'partnerShares': 'AAA=0.7;NFH=0.3',
        }, '1,000.00').map((part) => part.amount),
        [700, 300],
      );
      expect(splitRegistryMoney({'partner': 'AAA'}, '100'), isEmpty);
      expect(splitRegistryMoney({'partner': 'AAA, NFH'}, ''), isEmpty);
    });

    test('фильтр и список партнёров видят каждого', () {
      final rows = [
        {'partner': 'AAA, NFH'},
        {'partner': 'nfh'},
        {'partner': 'MAD'},
      ];
      expect(registryPartnerOptions(rows), ['AAA', 'MAD', 'NFH']);
      expect(
        filterRegistryRows(
          rows,
          const RegistryFilter(partners: {'NFH'}),
          const [],
        ),
        hasLength(2),
      );
    });
  });

  test('сумма счёта, старый PDF и коды системного листа', () {
    expect(registryAmountChange({'amount': '10'}, '0').problem, isNotNull);
    expect(registryAmountChange({'amount': '10'}, '1 250,505').to, 1250505);
    expect(registryAmountChange({'amount': '10'}, '1 250.505').to, 1250.51);
    expect(registryStalePdf({'amount': '2', 'pdfAmount': ''}), isEmpty);
    expect(
      registryStalePdf({'amount': '2', 'pdfAmount': '1'}),
      contains('в нём сумма 1'),
    );
    expect(
      normalizeRegistryRow({'partner': 'VBG'}, system: true)['partner'],
      'VBG',
    );
  });

  group('years and columns', () {
    test('labels and sheet names follow the web registry', () {
      expect(registryYearLabel(registrySystemYear), '2026 (система)');
      expect(registryYearLabel(registryChecklistYear), 'Check list');
      expect(registryYearLabel('2024'), '2024');
      expect(registrySheetName('2025'), 'Инвойс 2025');
      expect(registrySheetName(registrySystemYear), '2026 (система)');
      expect(registrySheetName(registryChecklistYear), 'check list');
      expect(registryYearIds.first, '2026');
      expect(registryYearIds.last, registryChecklistYear);
    });

    test('sheet modes decode with an active fallback', () {
      expect(registrySheetModeOf('archive'), RegistrySheetMode.archive);
      expect(registrySheetModeOf('system'), RegistrySheetMode.system);
      expect(registrySheetModeOf(null), RegistrySheetMode.active);
      expect(registrySheetModeOf('weird'), RegistrySheetMode.active);
    });

    test('usd column follows the amount column in money sheets', () {
      for (final year in ['2026', '2025', '2024', '2023', '2021']) {
        final keys = [for (final c in registryColumnsFor(year)) c.key];
        final amount = keys.indexOf('amount');
        expect(amount, isNonNegative, reason: year);
        expect(keys[amount + 1], registryUsdColumn, reason: year);
      }
      expect(registryColumnsFor('2021').map((c) => c.key), contains('uzbSia'));
      expect(
        registryColumnsFor(registryChecklistYear).map((c) => c.key),
        isNot(contains(registryUsdColumn)),
      );
      expect(
        registryColumnsFor('1999').map((c) => c.key),
        registryColumnsFor('2026').map((c) => c.key),
      );
    });

    test('system sheet renames and extends the 2026 columns', () {
      final cols = registryColumnsFor(registrySystemYear);
      final keys = [for (final c in cols) c.key];
      String label(String key) => cols.firstWhere((c) => c.key == key).label;

      expect(keys.where((k) => k == 'details'), hasLength(1));
      expect(keys.last, 'details');
      expect(label('details'), 'Внутреннее примечание');
      expect(keys[keys.indexOf(registryUsdColumn) + 1], 'partnerNote');
      expect(label('advanceFee'), 'Фактическая оплата');
      expect(keys[keys.indexOf('advanceFee') + 1], 'bankCommission');
      expect(label('billedTo'), 'Клиент');
      expect(label('dueOrPayment'), 'Срок оплаты');
      expect(label('clientNumber'), 'Номер инвойса');
      expect(keys, contains('invoicePdf'));
    });
  });

  group('codes', () {
    test('currency typos and spacing are normalized', () {
      expect(registryCurrencyCode(' usz '), 'UZS');
      expect(registryCurrencyCode('UZD'), 'UZS');
      expect(registryCurrencyCode('gbh'), 'GBP');
      expect(registryCurrencyCode('e ur'), 'EUR');
    });

    test('partner aliases map to canonical codes', () {
      expect(registryPartnerCodes('AAA, NFH;aaa'), ['AAA', 'NFH']);
      expect(registryPartnerCode('aa'), 'AAA');
      expect(registryPartnerCode(' VBG '), 'VGB');
      expect(registryPartnerCode('SHY'), 'SHMYU');
      expect(registryPartnerCode('XYZ'), 'XYZ');
      expect(registryPartnerCode('  '), '');
    });

    test('row normalization fixes currency and partner only', () {
      final row = normalizeRegistryRow({
        'currency': 'usz',
        'partner': 'NF',
        'billedTo': 'Client',
      });
      expect(row, {'currency': 'UZS', 'partner': 'NFH', 'billedTo': 'Client'});
      expect(normalizeRegistryRow({'currency': ' '}), {'currency': ' '});
    });
  });

  group('amounts', () {
    test('parses mixed thousand and decimal separators', () {
      expect(parseRegistryAmount('12 345,50'), 12345.5);
      expect(parseRegistryAmount('1.234,56'), 1234.56);
      expect(parseRegistryAmount('1,234.56'), 1234.56);
      expect(parseRegistryAmount('1,234'), 1234);
      expect(parseRegistryAmount('1.234.567'), 1234567);
      expect(parseRegistryAmount('100.'), 100);
      expect(parseRegistryAmount('-250'), -250);
      expect(parseRegistryAmount('500 USD'), 500);
    });

    test('rejects blanks, dashes and text', () {
      expect(parseRegistryAmount(''), isNull);
      expect(parseRegistryAmount('—'), isNull);
      expect(parseRegistryAmount('--'), isNull);
      expect(parseRegistryAmount('нет'), isNull);
    });

    test('formats with grouping and two decimals', () {
      expect(formatRegistryAmount(1234567.891), '1,234,567.89');
      expect(formatRegistryAmount(-1500), '-1,500.00');
      expect(formatRegistryAmount(0), '0.00');
      expect(formatRegistryAmount(999), '999.00');
      expect(formatRegistryAmount(double.nan), '');
    });

    test('cell formatting keeps unparsable text', () {
      expect(formatRegistryAmountCell(' 8 400,00 '), '8,400.00');
      expect(formatRegistryAmountCell('по договору'), 'по договору');
      expect(formatRegistryAmountCell('  '), '');
      expect(isRegistryMoneyKey('balance'), isTrue);
      expect(isRegistryMoneyKey(registryUsdColumn), isTrue);
      expect(isRegistryMoneyKey('seqNo'), isFalse);
    });
  });

  group('dates', () {
    test('parses iso and dotted dates from the first line', () {
      final iso = parseRegistryDay('2026-11-28T10:00:00');
      expect(iso?.iso, '2026-11-28');
      final dmy = parseRegistryDay('5.3.2025\nоплачено позже');
      expect(dmy?.ru, '05.03.2025');
      expect(dmy?.stamp, 20250305);
      expect(parseRegistryDay('01.02.2024 / 03.02.2024')?.iso, '2024-02-01');
    });

    test('rejects impossible or missing dates', () {
      expect(parseRegistryDay(''), isNull);
      expect(parseRegistryDay('не указана'), isNull);
      expect(parseRegistryDay('32.01.2026'), isNull);
      expect(parseRegistryDay('01.13.2026'), isNull);
      expect(parseRegistryDay('01.01.1980'), isNull);
    });

    test('system dates render in russian order', () {
      expect(registrySystemDate('2026-12-02'), '02.12.2026');
      expect(registrySystemDate('завтра'), 'завтра');
    });
  });

  group('usd equivalent', () {
    test('usd rows use their own amount', () {
      expect(
        registryAmountUsd({'amount': '12500', 'currency': 'usd'}),
        '12,500.00',
      );
    });

    test('foreign rows reuse a stored value only when the basis matches', () {
      final row = {
        'amount': '8 400,00',
        'currency': 'EUR',
        'issueDate': '28.11.2026',
        'amountUsd': '9,072.00',
        'amountUsdBasis': '8400|EUR|2026-11-28|rate',
      };
      expect(registryUsdBasis(row), '8400|EUR|2026-11-28');
      expect(registryAmountUsd(row), '9,072.00');
      expect(
        registryAmountUsd({...row, 'amountUsdBasis': '8000|EUR|2026-11-28'}),
        '—',
      );
      expect(registryAmountUsd({...row, 'amountUsd': ''}), '—');
      expect(registryAmountUsd({...row, 'issueDate': ''}), '—');
    });

    test('zero and missing amounts are handled', () {
      expect(registryAmountUsd({'amount': '0', 'currency': 'EUR'}), '0.00');
      expect(registryAmountUsd({'amount': '', 'currency': 'EUR'}), '');
      expect(registryAmountUsd({'amount': '10', 'currency': ''}), '');
      expect(
        registryUsdBasis({'amount': '10.5', 'currency': 'USD'}),
        '10.5|USD|-',
      );
    });
  });

  group('cell values', () {
    test('system sheet formats dates and partner lists', () {
      final row = {
        'issueDate': '2026-12-02',
        'partner': 'AAA ,VGB,',
        'amount': '1000',
      };
      expect(
        registryCellValue(registrySystemYear, row, 'issueDate'),
        '02.12.2026',
      );
      expect(registryCellValue(registrySystemYear, row, 'partner'), 'AAA, VGB');
      expect(registryCellValue(registrySystemYear, row, 'amount'), '1,000.00');
      expect(registryCellValue('2026', row, 'issueDate'), '2026-12-02');
      expect(registryCellValue('2026', row, 'missing'), '');
      expect(
        registryCellValue('2026', {
          'amount': '5',
          'currency': 'USD',
        }, registryUsdColumn),
        '5.00',
      );
    });

    test('invoice id prefers the explicit field', () {
      expect(registryInvoiceId({'invoiceId': ' abc ', 'id': 'sys-1'}), 'abc');
      expect(registryInvoiceId({'id': 'sys-42'}), '42');
      expect(registryInvoiceId({'id': '5'}), '');
    });
  });

  group('statuses', () {
    test('normalization trims, collapses and resolves aliases', () {
      expect(
        normalizeRegistryStatus('  ольге   направила.. '),
        'Ольге направить',
      );
      expect(normalizeRegistryStatus('Оплачен клиентом'), 'Оплачен');
      expect(normalizeRegistryStatus('выставлен'), 'Выставлен');
      expect(normalizeRegistryStatus('  '), '');
    });

    test('sheet options merge defaults with row statuses', () {
      final options = registryStatusOptions('2026', [
        {'statusNote': 'Просмотрен'},
        {'statusNote': 'новый статус.'},
        {'statusNote': 'Выставлен'},
      ]);
      expect(options, [...registryStatuses, 'Аннулирован', 'Новый статус']);
      expect(
        registryStatusOptions(registrySystemYear, _rows),
        registrySystemStatuses,
      );
    });

    test('tones map known, empty and legacy statuses', () {
      expect(registryToneOf('оплачен'), RegistryTone.paid);
      expect(registryToneOf('Ольге направила'), RegistryTone.olga);
      expect(registryToneOf('Просрочен'), RegistryTone.overdue);
      expect(registryToneOf(''), RegistryTone.empty);
      expect(registryToneOf('Аннулирован'), RegistryTone.legacy);
    });
  });

  group('filter', () {
    test('empty filter keeps every row', () {
      expect(filterRegistryRows(_rows, const RegistryFilter(), _keys), _rows);
      expect(const RegistryFilter().activeCount, 0);
    });

    test('search is case-insensitive across the given keys', () {
      final f = const RegistryFilter(search: ' DILIGENCE ');
      expect(_ids(filterRegistryRows(_rows, f, _keys)), ['2']);
      expect(
        filterRegistryRows(_rows, const RegistryFilter(search: 'VGB'), _keys),
        isEmpty,
      );
    });

    test('partner, client and currency sets match normalized values', () {
      expect(
        _ids(
          filterRegistryRows(
            _rows,
            const RegistryFilter(partners: {'aaa'}),
            _keys,
          ),
        ),
        ['1', '3'],
      );
      expect(
        _ids(
          filterRegistryRows(
            _rows,
            const RegistryFilter(clients: {'MASDAR CLEAN ENERGY'}),
            _keys,
          ),
        ),
        ['1', '3'],
      );
      expect(
        _ids(
          filterRegistryRows(
            _rows,
            const RegistryFilter(currencies: {'eur', ' '}),
            _keys,
          ),
        ),
        ['2'],
      );
    });

    test('statuses compare normalized labels and skip blanks', () {
      expect(
        _ids(
          filterRegistryRows(
            _rows,
            const RegistryFilter(statuses: {'Оплачен', 'черновик'}),
            _keys,
          ),
        ),
        ['2', '4'],
      );
    });

    test('number query matches sequence or client number', () {
      expect(
        _ids(
          filterRegistryRows(
            _rows,
            const RegistryFilter(numberQuery: '40'),
            _keys,
          ),
        ),
        ['2'],
      );
      expect(
        _ids(
          filterRegistryRows(
            _rows,
            const RegistryFilter(numberQuery: 'kl-2026'),
            _keys,
          ),
        ),
        ['1', '2', '3'],
      );
    });

    test('date range and months drop undated rows', () {
      expect(
        _ids(
          filterRegistryRows(
            _rows,
            const RegistryFilter(
              dateFrom: RegistryDay(2026, 11, 1),
              dateTo: RegistryDay(2026, 11, 30),
            ),
            _keys,
          ),
        ),
        ['2'],
      );
      expect(
        _ids(
          filterRegistryRows(
            _rows,
            const RegistryFilter(dateFrom: RegistryDay(2026, 11, 28)),
            _keys,
          ),
        ),
        ['1', '2'],
      );
      expect(
        _ids(
          filterRegistryRows(
            _rows,
            const RegistryFilter(months: {10, 12}),
            _keys,
          ),
        ),
        ['1', '3'],
      );
    });

    test('active count, copy and clear', () {
      const f = RegistryFilter(
        search: 'x',
        partners: {'AAA'},
        clients: {'c'},
        currencies: {'USD'},
        statuses: {'Оплачен'},
        numberQuery: '1',
        dateFrom: RegistryDay(2026, 1, 1),
        months: {1},
      );
      expect(f.activeCount, 7);
      expect(const RegistryFilter(numberQuery: '  ').activeCount, 0);

      final noDates = f.copyWith(clearDates: true);
      expect(noDates.dateFrom, isNull);
      expect(noDates.partners, {'AAA'});
      expect(f.copyWith(numberQuery: '2').dateFrom?.iso, '2026-01-01');

      final cleared = f.cleared();
      expect(cleared.search, 'x');
      expect(cleared.activeCount, 0);
    });
  });

  group('options and totals', () {
    test('partner, client and currency options are unique and sorted', () {
      expect(registryPartnerOptions(_rows), ['AAA', 'NFH', 'VGB']);
      expect(registryClientOptions(_rows), [
        'ACWA Power',
        'Masdar Clean Energy',
        'Без даты',
      ]);
      expect(
        registryCurrencyOptions([
          ..._rows,
          {'currency': 'usd'},
        ]),
        ['EUR', 'USD', 'UZS'],
      );
    });

    test('totals sum parsable amounts per currency by frequency', () {
      final totals = registryTotalsByCurrency(_rows);
      expect(totals.map((t) => t.currency), ['USD', 'EUR']);
      expect(totals.first.amount, 15700);
      expect(totals.first.count, 2);
      expect(totals.last.amount, 8400);
      expect(registryTotalsByCurrency(const []), isEmpty);
    });

    test('month names cover the year', () {
      expect(ruMonths, hasLength(12));
      expect(ruMonths.first, 'Январь');
      expect(ruMonths.last, 'Декабрь');
    });
  });

  group('editing rules', () {
    test('only system invoices and saved manual rows are editable', () {
      expect(
        registryRowEditable(registrySystemYear, const {'id': 'sys-7'}),
        isTrue,
      );
      expect(registryRowEditable(registrySystemYear, const {}), isFalse);
      expect(registryRowEditable('2026', const {'id': '7'}), isTrue);
      expect(registryRowEditable('2026', const {'id': 'row-1'}), isFalse);
      expect(registryRowEditable('2025', const {'id': '7'}), isFalse);
    });

    test('paid change keeps only the difference', () {
      const row = {'advanceFee': '1,000.50'};
      expect(registryPaidChange(row, '1 500.50').delta, 500);
      expect(registryPaidChange(row, '900').problem, isNotNull);
      expect(registryPaidChange(row, 'x').problem, isNotNull);
      expect(registryPaidChange(const {}, '10').from, 0);
    });

    test('same client invoices are matched by the exact name', () {
      final rows = [
        {'id': 'sys-1', 'billedTo': 'Acme '},
        {'id': 'sys-2', 'billedTo': 'Acme'},
        {'id': 'sys-3', 'billedTo': 'Other'},
        {'id': '4', 'billedTo': 'Acme'},
      ];
      expect(registrySameClientInvoices(rows, rows.first), ['1', '2']);
    });
  });
}
