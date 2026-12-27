import 'dart:typed_data';

import '../../../../core/export/xlsx.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/expense_sections.dart';
import '../../domain/expense_report.dart';

const _navy = '1E293B';
const _header = '334155';
const _accent = '4F46E5';
const _white = 'FFFFFF';
const _muted = '64748B';
const _soft = 'F1F5F9';
const _rowEven = 'F8FAFC';
const _totalFill = 'EEF2F9';
const _line = 'E2E8F0';
const _lineDark = '94A3B8';

const _uzs = '#,##0';
const _usd = '#,##0.00';

const _title = XlsxStyle(
  size: 14,
  bold: true,
  color: _white,
  fill: _navy,
  align: XlsxAlign.center,
);
const _subtitle = XlsxStyle(
  italic: true,
  color: 'B0BEC5',
  fill: _navy,
  align: XlsxAlign.center,
);
const _meta = XlsxStyle(italic: true, color: _muted, fill: _soft);
const _metaRight = XlsxStyle(
  italic: true,
  color: _muted,
  fill: _soft,
  align: XlsxAlign.right,
);
const _metaCenter = XlsxStyle(
  italic: true,
  color: _muted,
  fill: _soft,
  align: XlsxAlign.center,
  wrap: true,
);

const _columns = <(String, String, double, XlsxAlign, String?)>[
  ('№', 'No.', 6, XlsxAlign.center, null),
  ('Описание расхода', 'Description of the expense', 46, XlsxAlign.left, null),
  ('Автор', 'Author / Submitter', 28, XlsxAlign.left, null),
  ('Клиент', 'Client', 28, XlsxAlign.left, null),
  ('Дата расхода', 'Date of incurred expense', 14, XlsxAlign.center, null),
  ('Тип расхода', 'Expense type', 20, XlsxAlign.center, null),
  ('Возмещение', 'Reimbursable / Non-reimbursable', 16, XlsxAlign.center, null),
  ('Сумма в сумах', 'Amount in UZS', 18, XlsxAlign.right, _uzs),
  (
    'Курс UZS / USD',
    'UZS per 1 USD (official rate)',
    16,
    XlsxAlign.right,
    '#,##0.000',
  ),
  ('Эквивалент, USD', 'Equivalent amount, USD', 18, XlsxAlign.right, _usd),
  ('Статус', 'Status', 20, XlsxAlign.center, null),
  ('Способ оплаты', 'Payment method', 18, XlsxAlign.center, null),
  ('Проект', 'Project', 28, XlsxAlign.left, null),
  ('Контрагент', 'Vendor / counterparty', 26, XlsxAlign.left, null),
  ('Комментарий', 'Comment', 36, XlsxAlign.left, null),
];

XlsxStyle _data(int index, XlsxAlign align, String? format) => XlsxStyle(
  fill: index.isEven ? _white : _rowEven,
  border: _line,
  align: align,
  format: format,
);

XlsxStyle _totalStyle(XlsxAlign align, [String? format]) => XlsxStyle(
  bold: true,
  fill: _totalFill,
  border: _lineDark,
  align: align,
  format: format,
);

XlsxRow _filled(int count, XlsxStyle style, Object? first, double height) =>
    XlsxRow([
      for (var i = 0; i < count; i++) XlsxCell(i == 0 ? first : null, style),
    ], height: height);

List<Object?> _values(int index, Expense e, ExpenseProjectLabels projects) => [
  index + 1,
  e.description,
  expenseAuthorLabel(e),
  expenseClientName(e, projects),
  expenseDotDate(e.date),
  expenseTypeName(e),
  expenseReimbursableName(e),
  e.amount,
  e.exchangeRate ?? 0,
  e.equivalentAmount ?? 0,
  e.statusLabel,
  ExpenseCatalog.paymentLabel(e.paymentMethod) ?? '',
  expenseProjectName(e, projects),
  e.vendor ?? '',
  e.comment ?? '',
];

Uint8List buildExpenseReportXlsx(
  ExpenseReportDocument document,
  ExpenseProjectLabels projects,
  DateTime now,
) {
  final rows = document.rows;
  final today = expenseDotDate(now);
  final from = document.range.from;
  final period =
      '${from == null ? '—' : expenseDotDate(from)} — '
      '${expenseDotDate(document.range.to ?? now)}';
  final last = xlsxColumn(_columns.length - 1);
  final totalRow = rows.length + 6;
  final total = sliceExpenses(rows, (_) => '').firstOrNull;
  final title = document.title;
  final printTitle = title.length > 200 ? title.substring(0, 200) : title;

  final report = XlsxSheet(
    name: 'Отчёт (Report)',
    widths: [for (final c in _columns) c.$3],
    tabColor: _accent,
    gridLines: false,
    landscape: true,
    frozenRows: 5,
    filterRow: 5,
    header: '&C&B${printTitle.replaceAll('&', '&&')}',
    footer: '&LKosta Legal&C&P / &N&R$today',
    merges: [
      'A1:${last}1',
      'A2:${last}2',
      'A3:F3',
      'G3:${last}3',
      'A4:${last}4',
      'A$totalRow:G$totalRow',
    ],
    rows: [
      _filled(_columns.length, _title, title.toUpperCase(), 36),
      _filled(_columns.length, _subtitle, 'COMPANY EXPENSE REPORT', 16),
      XlsxRow([
        for (var i = 0; i < _columns.length; i++)
          XlsxCell(switch (i) {
            0 =>
              'Период / Period: $period    |    Записей / Records: ${rows.length}',
            6 => 'Сформирован / Generated: $today',
            _ => null,
          }, i < 6 ? _meta : _metaRight),
      ], height: 18),
      _filled(_columns.length, _meta, null, 4),
      XlsxRow([
        for (final (ru, en, _, align, _) in _columns)
          XlsxCell(
            '$ru\n$en',
            XlsxStyle(
              size: 8.5,
              bold: true,
              color: _white,
              fill: _header,
              border: '475569',
              align: align,
              wrap: true,
            ),
          ),
      ], height: 44),
      for (final (index, e) in rows.indexed)
        XlsxRow([
          for (final (i, value) in _values(index, e, projects).indexed)
            XlsxCell(value, _data(index, _columns[i].$4, _columns[i].$5)),
        ], height: 17),
      XlsxRow([
        for (var i = 0; i < _columns.length; i++)
          switch (i) {
            0 => XlsxCell(
              'ИТОГО / TOTAL  (${rows.length} записей / records)',
              _totalStyle(XlsxAlign.center),
            ),
            7 when rows.isNotEmpty => XlsxCell(
              total?.uzs ?? 0,
              _totalStyle(XlsxAlign.right, '#,##0 "UZS"'),
              formula: 'SUM(H6:H${totalRow - 1})',
            ),
            9 when rows.isNotEmpty => XlsxCell(
              total?.usd ?? 0,
              _totalStyle(XlsxAlign.right, '#,##0.00 "USD"'),
              formula: 'SUM(J6:J${totalRow - 1})',
            ),
            _ => XlsxCell(null, _totalStyle(XlsxAlign.right)),
          },
      ], height: 20),
    ],
  );
  return buildXlsx([report, _summarySheet(rows)]);
}

XlsxSheet _summarySheet(List<Expense> rows) {
  List<ExpenseSlice> ordered(List<String> order, String Function(Expense) of) {
    int rank(ExpenseSlice s) {
      final i = order.indexOf(s.label);
      return i < 0 ? order.length : i;
    }

    return sliceExpenses(rows, of)..sort((a, b) => rank(a).compareTo(rank(b)));
  }

  final out = <XlsxRow>[
    _filled(4, _title, 'СВОДКА ПО РАСХОДАМ / EXPENSE SUMMARY', 30),
    const XlsxRow([], height: 4),
  ];
  final merges = <String>['A1:D1'];

  void table(String title, List<ExpenseSlice> slices) {
    merges.add('A${out.length + 1}:D${out.length + 1}');
    out.add(
      _filled(
        4,
        const XlsxStyle(
          size: 10,
          bold: true,
          color: _white,
          fill: _header,
          align: XlsxAlign.center,
        ),
        title,
        22,
      ),
    );
    out.add(
      XlsxRow([
        for (final (i, label) in const [
          'Категория / Category',
          'Кол-во / Count',
          'Сумма, UZS / Amount, UZS',
          'Экв., USD / Equiv., USD',
        ].indexed)
          XlsxCell(
            label,
            XlsxStyle(
              size: 8.5,
              bold: true,
              color: _white,
              fill: '475569',
              border: _line,
              align: i == 0 ? XlsxAlign.left : XlsxAlign.right,
              wrap: true,
            ),
          ),
      ], height: 26),
    );
    var count = 0;
    var uzs = 0.0;
    var usd = 0.0;
    for (final (i, slice) in slices.indexed) {
      count += slice.count;
      uzs += slice.uzs;
      usd += slice.usd;
      out.add(
        XlsxRow([
          XlsxCell(slice.label, _data(i, XlsxAlign.left, null)),
          XlsxCell(slice.count, _data(i, XlsxAlign.right, null)),
          XlsxCell(slice.uzs, _data(i, XlsxAlign.right, _uzs)),
          XlsxCell(slice.usd, _data(i, XlsxAlign.right, _usd)),
        ], height: 16),
      );
    }
    out
      ..add(
        XlsxRow([
          XlsxCell('Итого / Total', _totalStyle(XlsxAlign.center)),
          XlsxCell(count, _totalStyle(XlsxAlign.right)),
          XlsxCell(uzs, _totalStyle(XlsxAlign.right, _uzs)),
          XlsxCell(usd, _totalStyle(XlsxAlign.right, _usd)),
        ], height: 18),
      )
      ..add(const XlsxRow([]));
  }

  table(
    'По типу расхода / By expense type',
    ordered(ExpenseCatalog.types.values.toList(), expenseTypeName),
  );
  table(
    'По статусу / By status',
    ordered([
      for (final s in ExpenseStatus.values) s.label,
    ], (e) => e.statusLabel),
  );
  table(
    'По возмещаемости / By reimbursable type',
    ordered(const ['Возмещаемый клиентом'], expenseReimbursableName),
  );
  return XlsxSheet(
    name: 'Сводка (Summary)',
    widths: const [32, 14, 22, 20],
    tabColor: '0891B2',
    gridLines: false,
    merges: merges,
    rows: out,
  );
}

Uint8List buildExpenseTableXlsx(
  ExpenseReportDocument document,
  ExpenseProjectLabels projects,
) {
  final columns = [
    for (final c in ExpenseReportColumn.values)
      if (document.columns.contains(c)) c,
  ];
  final last = xlsxColumn(columns.length - 1);
  String iso(DateTime? d) => d == null ? '—' : expenseDotDate(d);
  return buildXlsx([
    XlsxSheet(
      name: 'Таблица (Table)',
      widths: [for (final c in columns) c.width],
      tabColor: _accent,
      landscape: true,
      frozenRows: 4,
      filterRow: 4,
      merges: columns.length < 2
          ? const []
          : ['A1:${last}1', 'A2:${last}2', 'A3:${last}3'],
      rows: [
        _filled(
          columns.length,
          _title,
          '${document.title} — выбранные столбцы'.toUpperCase(),
          30,
        ),
        _filled(
          columns.length,
          _metaCenter,
          'Период (дата расхода): ${iso(document.range.from)} — '
          '${iso(document.range.to)} · записей после фильтров: '
          '${document.rows.length} · загружено с сервера: ${document.loaded}',
          20,
        ),
        _filled(columns.length, _meta, null, 6),
        XlsxRow([
          for (final c in columns)
            XlsxCell(
              c.label,
              const XlsxStyle(
                bold: true,
                color: _white,
                fill: _header,
                border: _line,
                wrap: true,
              ),
            ),
        ], height: 26),
        for (final (index, e) in document.rows.indexed)
          XlsxRow([
            for (final c in columns)
              XlsxCell(
                c.value(e, projects),
                XlsxStyle(
                  fill: index.isEven ? _white : _rowEven,
                  border: _line,
                  wrap: true,
                  align: switch (c) {
                    ExpenseReportColumn.amountUzs ||
                    ExpenseReportColumn.equivalentUsd => XlsxAlign.right,
                    _ => XlsxAlign.left,
                  },
                  format: switch (c) {
                    ExpenseReportColumn.amountUzs => _uzs,
                    ExpenseReportColumn.equivalentUsd => _usd,
                    _ => null,
                  },
                ),
              ),
          ]),
      ],
    ),
  ]);
}
