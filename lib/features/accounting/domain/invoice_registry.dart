typedef RegistryRow = Map<String, String>;

enum RegistrySheetMode { active, archive, system }

RegistrySheetMode registrySheetModeOf(String? raw) => switch (raw) {
  'archive' => RegistrySheetMode.archive,
  'system' => RegistrySheetMode.system,
  _ => RegistrySheetMode.active,
};

class RegistryYear {
  const RegistryYear({
    required this.id,
    required this.sheetName,
    required this.mode,
    required this.rowCount,
  });

  final String id;
  final String sheetName;
  final RegistrySheetMode mode;
  final int rowCount;
}

class RegistrySheet {
  const RegistrySheet({
    required this.year,
    required this.sheetName,
    required this.mode,
    required this.rows,
  });

  final String year;
  final String sheetName;
  final RegistrySheetMode mode;
  final List<RegistryRow> rows;
}

class RegistryColumn {
  const RegistryColumn(this.key, this.label, {this.wide = false});

  final String key;
  final String label;
  final bool wide;
}

const registrySystemYear = '2026-system';
const registryChecklistYear = 'checklist';
const registryUsdColumn = 'amountUsd';

const registryYearIds = [
  '2026',
  registrySystemYear,
  '2025',
  '2024',
  '2023',
  '2022',
  '2021',
  '2020',
  registryChecklistYear,
];

String registryYearLabel(String id) => switch (id) {
  registrySystemYear => '2026 (система)',
  registryChecklistYear => 'Check list',
  _ => id,
};

const _usd = RegistryColumn(registryUsdColumn, 'Сумма в \$');

List<RegistryColumn> _withUsd(List<RegistryColumn> columns) => [
  for (final c in columns) ...[c, if (c.key == 'amount') _usd],
];

final _col2026 = _withUsd(const [
  RegistryColumn('seqNo', '№'),
  RegistryColumn('billedTo', 'Кому выставлено', wide: true),
  RegistryColumn('currency', 'Валюта'),
  RegistryColumn('amount', 'Выставленная сумма'),
  RegistryColumn('details', 'Детали', wide: true),
  RegistryColumn('partner', 'Партнёр'),
  RegistryColumn('issueDate', 'Дата выставления'),
  RegistryColumn('dueOrPayment', 'Предполагаемая дата оплаты', wide: true),
  RegistryColumn('clientNumber', 'Номер инвойса для Клиента'),
  RegistryColumn('statusNote', 'Статус'),
  RegistryColumn('advanceFee', 'Пред.вознаграждение', wide: true),
  RegistryColumn('balance', 'Остаток'),
]);

final _col2025 = _withUsd(const [
  RegistryColumn('seqNo', '№'),
  RegistryColumn('billedTo', 'Кому выставлено', wide: true),
  RegistryColumn('currency', 'Валюта'),
  RegistryColumn('amount', 'Выставленная сумма'),
  RegistryColumn('details', 'Детали', wide: true),
  RegistryColumn('partner', 'Партнёр'),
  RegistryColumn('issueDate', 'Дата выставления'),
  RegistryColumn('dueOrPayment', 'Дата оплаты', wide: true),
  RegistryColumn('clientNumber', 'Номер'),
  RegistryColumn('statusNote', 'Статус'),
  RegistryColumn('advanceFee', 'Пред.вознаграждение', wide: true),
  RegistryColumn('balance', 'Остаток'),
]);

final _col2024 = _withUsd(const [
  RegistryColumn('seqNo', '№'),
  RegistryColumn('billedTo', 'Кому выставлено', wide: true),
  RegistryColumn('currency', 'Валюта'),
  RegistryColumn('amount', 'Сумма'),
  RegistryColumn('details', 'Детали', wide: true),
  RegistryColumn('issueDate', 'Дата выставления'),
  RegistryColumn('dueOrPayment', 'Дата оплаты', wide: true),
  RegistryColumn('clientNumber', 'Номер'),
  RegistryColumn('statusNote', 'Статус'),
  RegistryColumn('advanceFee', 'Пред.вознаграждение', wide: true),
  RegistryColumn('balance', 'Остаток'),
]);

final _colLegacy = _withUsd(const [
  RegistryColumn('seqNo', '№'),
  RegistryColumn('issueDate', 'Дата выставления'),
  RegistryColumn('dueOrPayment', 'Дата оплаты', wide: true),
  RegistryColumn('clientNumber', 'Номер'),
  RegistryColumn('billedTo', 'Клиент', wide: true),
  RegistryColumn('amount', 'Сумма'),
  RegistryColumn('currency', 'Валюта'),
  RegistryColumn('details', 'Детали', wide: true),
  RegistryColumn('statusNote', 'Статус'),
]);

final _colUzbSia = _withUsd(const [
  RegistryColumn('seqNo', '№'),
  RegistryColumn('issueDate', 'Дата выставления'),
  RegistryColumn('dueOrPayment', 'Дата оплаты', wide: true),
  RegistryColumn('clientNumber', 'Номер'),
  RegistryColumn('billedTo', 'Клиент', wide: true),
  RegistryColumn('amount', 'Сумма'),
  RegistryColumn('currency', 'Валюта'),
  RegistryColumn('details', 'Детали', wide: true),
  RegistryColumn('uzbSia', 'UZB/SIA'),
  RegistryColumn('statusNote', 'Статус'),
]);

const _colChecklist = [
  RegistryColumn('seqNo', '№'),
  RegistryColumn('billedTo', 'Client', wide: true),
  RegistryColumn('proposal', 'Proposal'),
  RegistryColumn('contractDraft', 'Contract Draft'),
  RegistryColumn('contractSigned', 'Contract signed'),
  RegistryColumn('addAgreement', 'Доп согл', wide: true),
  RegistryColumn('invoice', 'Invoice'),
  RegistryColumn('actStamp', 'Счет фактура печать/подпись', wide: true),
  RegistryColumn('issued', 'Выставлено'),
  RegistryColumn('received', 'Получено'),
  RegistryColumn('comments', 'КОММЕНТАРИИ', wide: true),
];

const _systemLabels = {
  'billedTo': 'Клиент',
  'dueOrPayment': 'Срок оплаты',
  'clientNumber': 'Номер инвойса',
};

List<RegistryColumn> _systemColumns() => [
  for (final c in _col2026)
    if (c.key == 'details')
      ...const <RegistryColumn>[]
    else if (c.key == registryUsdColumn) ...[
      c,
      const RegistryColumn(
        'partnerNote',
        'Примечание для партнера',
        wide: true,
      ),
    ] else if (c.key == 'advanceFee') ...const [
      RegistryColumn('advanceFee', 'Фактическая оплата'),
      RegistryColumn('bankCommission', 'Банк комиссия'),
    ] else
      RegistryColumn(c.key, _systemLabels[c.key] ?? c.label, wide: c.wide),
  const RegistryColumn('invoicePdf', 'PDF'),
  const RegistryColumn('details', 'Внутреннее примечание', wide: true),
];

List<RegistryColumn> registryColumnsFor(String year) => switch (year) {
  registrySystemYear => _systemColumns(),
  '2025' => _col2025,
  '2024' => _col2024,
  '2023' || '2022' => _colLegacy,
  '2021' || '2020' => _colUzbSia,
  registryChecklistYear => _colChecklist,
  _ => _col2026,
};

String registrySheetName(String year) => switch (year) {
  registrySystemYear => '2026 (система)',
  registryChecklistYear => 'check list',
  _ => 'Инвойс $year',
};

const _currencyFixes = {'USZ': 'UZS', 'UZD': 'UZS', 'GBH': 'GBP'};

String registryCurrencyCode(String raw) {
  final up = raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  return _currencyFixes[up] ?? up;
}

const _partnerFixes = {
  'AA': 'AAA',
  'VG': 'VGB',
  'VBG': 'VGB',
  'NH': 'NFH',
  'NF': 'NFH',
  'MD': 'MAD',
  'SHYU': 'SHMYU',
  'SHY': 'SHMYU',
};

String registryPartnerCode(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return t;
  return _partnerFixes[t] ?? _partnerFixes[t.toUpperCase()] ?? t;
}

List<String> registryPartnerCodes(String raw) {
  final byKey = <String, String>{};
  for (final piece in raw.split(RegExp(r'[,;/\n]+'))) {
    final code = piece.trim();
    if (code.isNotEmpty) byKey.putIfAbsent(code.toUpperCase(), () => code);
  }
  return byKey.values.toList();
}

typedef PartnerShare = ({String partner, double share});

List<PartnerShare> registryPartnerShares(RegistryRow row) {
  final partners = [
    for (final code in registryPartnerCodes(row['partner'] ?? ''))
      code.toUpperCase(),
  ];
  if (partners.isEmpty) return const [];
  final given = <String, double>{};
  for (final piece in (row['partnerShares'] ?? '').split(';')) {
    final parts = piece.split('=');
    final code = parts.first.trim().toUpperCase();
    final share = parts.length < 2 ? null : double.tryParse(parts[1].trim());
    if (share == null || !share.isFinite || share < 0) continue;
    if (partners.contains(code)) given[code] = (given[code] ?? 0) + share;
  }
  final total = given.values.fold<double>(0, (sum, share) => sum + share);
  final complete = given.length == partners.length && total > 0;
  return [
    for (final partner in partners)
      (
        partner: partner,
        share: complete ? given[partner]! / total : 1 / partners.length,
      ),
  ];
}

List<({String partner, double amount})> splitRegistryMoney(
  RegistryRow row,
  String raw,
) {
  final total = parseRegistryAmount(raw);
  final shares = registryPartnerShares(row);
  if (total == null || total <= 0 || shares.length < 2) return const [];
  final cents = (total * 100).round();
  final exact = [for (final item in shares) cents * item.share];
  final parts = [for (final value in exact) (value + 1e-9).floor()];
  final order = [for (var i = 0; i < shares.length; i++) i]
    ..sort((a, b) {
      final byRest = (exact[b] - parts[b]).compareTo(exact[a] - parts[a]);
      return byRest != 0 ? byRest : a.compareTo(b);
    });
  var rest = cents - parts.fold<int>(0, (sum, part) => sum + part);
  for (var i = 0; rest > 0; i = (i + 1) % order.length, rest--) {
    parts[order[i]]++;
  }
  return [
    for (final (i, item) in shares.indexed)
      (partner: item.partner, amount: parts[i] / 100),
  ];
}

bool isRegistryRevenue(RegistryRow row) => !const {
  'отменён',
  'отменен',
  'черновик',
}.contains((row['statusNote'] ?? '').trim().toLowerCase());

String registryStalePdf(RegistryRow row) {
  final printed = (row['pdfAmount'] ?? '').trim();
  return printed.isEmpty
      ? ''
      : 'PDF не обновлён: в нём сумма $printed, а в счёте уже '
            '${row['amount'] ?? ''}. Загрузите новый PDF.';
}

({double from, double to, String? problem}) registryAmountChange(
  RegistryRow row,
  String raw,
) {
  final from = parseRegistryAmount(row['amount'] ?? '') ?? 0;
  final to = parseRegistryAmount(raw);
  if (to == null || to < 0.005) {
    return (
      from: from,
      to: from,
      problem: 'Введите сумму больше нуля, например 1 250.50',
    );
  }
  return (from: from, to: (to * 100).round() / 100, problem: null);
}

RegistryRow normalizeRegistryRow(RegistryRow row, {bool system = false}) {
  final out = Map<String, String>.of(row);
  final currency = out['currency'];
  if (currency != null && currency.trim().isNotEmpty) {
    out['currency'] = registryCurrencyCode(currency);
  }
  final partner = out['partner'];
  if (!system && partner != null && partner.trim().isNotEmpty) {
    out['partner'] = registryPartnerCode(partner);
  }
  return out;
}

double? parseRegistryAmount(String raw) {
  var s = raw.trim().replaceAll(RegExp(r'\s'), '').replaceAll(' ', '');
  if (s.isEmpty || RegExp(r'^[-—–]+$').hasMatch(s)) return null;
  final lastComma = s.lastIndexOf(',');
  final lastDot = s.lastIndexOf('.');
  if (lastComma >= 0 && lastDot >= 0) {
    s = lastComma > lastDot
        ? s.replaceAll('.', '').replaceFirst(',', '.')
        : s.replaceAll(',', '');
  } else if (lastComma >= 0) {
    final frac = s.length - lastComma - 1;
    s = frac == 1 || frac == 2
        ? s.replaceFirst(',', '.')
        : s.replaceAll(',', '');
  } else if (lastDot >= 0) {
    if ('.'.allMatches(s).length > 1) {
      s = s.replaceAll('.', '');
    } else if (s.endsWith('.')) {
      s = s.substring(0, s.length - 1);
    }
  }
  final m = RegExp(r'^[-+]?\d*\.?\d+(?:[eE][-+]?\d+)?').firstMatch(s);
  if (m == null) return null;
  return double.tryParse(m.group(0)!);
}

String formatRegistryAmount(double n) {
  if (!n.isFinite) return '';
  final negative = n < 0;
  final fixed = n.abs().toStringAsFixed(2);
  final dot = fixed.indexOf('.');
  final whole = fixed.substring(0, dot);
  final buf = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
    buf.write(whole[i]);
  }
  return '${negative ? '-' : ''}$buf${fixed.substring(dot)}';
}

String formatRegistryAmountCell(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return '';
  final n = parseRegistryAmount(t);
  return n == null ? raw : formatRegistryAmount(n);
}

bool isRegistryMoneyKey(String key) =>
    key == 'amount' || key == registryUsdColumn || key == 'balance';

class RegistryDay {
  const RegistryDay(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  int get stamp => year * 10000 + month * 100 + day;

  String get iso =>
      '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  String get ru =>
      '${day.toString().padLeft(2, '0')}.${month.toString().padLeft(2, '0')}.$year';
}

RegistryDay? _day(int y, int m, int d) {
  if (m < 1 || m > 12 || d < 1 || d > 31 || y < 1990 || y > 2100) return null;
  return RegistryDay(y, m, d);
}

RegistryDay? parseRegistryDay(String raw) {
  final head = raw.split(RegExp(r'[\n/]')).first.trim();
  if (head.isEmpty) return null;
  final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(head);
  if (iso != null) {
    return _day(
      int.parse(iso.group(1)!),
      int.parse(iso.group(2)!),
      int.parse(iso.group(3)!),
    );
  }
  final dmy = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})').firstMatch(head);
  if (dmy != null) {
    return _day(
      int.parse(dmy.group(3)!),
      int.parse(dmy.group(2)!),
      int.parse(dmy.group(1)!),
    );
  }
  return null;
}

String _basisAmount(double amount) {
  final rounded = (amount * 1e8).round() / 1e8;
  if (rounded == rounded.roundToDouble()) return rounded.toInt().toString();
  return rounded.toString();
}

String? registryUsdBasis(RegistryRow row) {
  final amount = parseRegistryAmount(row['amount'] ?? '');
  if (amount == null) return null;
  final code = registryCurrencyCode(row['currency'] ?? '');
  if (code.isEmpty) return null;
  final iso = parseRegistryDay(row['issueDate'] ?? '')?.iso ?? '-';
  if (code != 'USD' && iso == '-') return null;
  return '${_basisAmount(amount)}|$code|$iso';
}

String _basisKey(String basis) {
  final parts = basis.split('|');
  if (parts.length < 3 || parts.take(3).any((p) => p.isEmpty)) return '';
  return parts.take(3).join('|');
}

String registryAmountUsd(RegistryRow row) {
  final amount = parseRegistryAmount(row['amount'] ?? '');
  if (amount == null) return '';
  final code = registryCurrencyCode(row['currency'] ?? '');
  if (code.isEmpty) return '';
  if (code == 'USD' || amount == 0) return formatRegistryAmount(amount);
  final basis = registryUsdBasis(row);
  final saved = (row[registryUsdColumn] ?? '').trim();
  final savedBasis = (row['amountUsdBasis'] ?? '').trim();
  if (saved.isEmpty || basis == null || _basisKey(savedBasis) != basis) {
    return '—';
  }
  return saved;
}

String registrySystemDate(String value) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value.trim());
  return m == null ? value : '${m.group(3)}.${m.group(2)}.${m.group(1)}';
}

String registryCellValue(String year, RegistryRow row, String key) {
  if (key == registryUsdColumn) return registryAmountUsd(row);
  final raw = row[key] ?? '';
  if (year == registrySystemYear) {
    if (key == 'issueDate' || key == 'dueOrPayment') {
      return registrySystemDate(raw);
    }
    if (key == 'partner') {
      return raw
          .split(RegExp(r'\s*,\s*'))
          .where((p) => p.isNotEmpty)
          .join(', ');
    }
  }
  if (isRegistryMoneyKey(key)) return formatRegistryAmountCell(raw);
  return raw;
}

String registryInvoiceId(RegistryRow row) {
  final explicit = (row['invoiceId'] ?? '').trim();
  if (explicit.isNotEmpty) return explicit;
  final id = row['id'] ?? '';
  return id.startsWith('sys-') ? id.substring(4) : '';
}

const registryManualYear = '2026';

bool registryRowEditable(String year, RegistryRow row) => switch (year) {
  registrySystemYear => registryInvoiceId(row).isNotEmpty,
  registryManualYear => !(row['id'] ?? 'row-').startsWith('row-'),
  _ => false,
};

List<String> registrySameClientInvoices(
  List<RegistryRow> rows,
  RegistryRow row,
) {
  final name = (row['billedTo'] ?? '').trim();
  return [
    for (final r in rows)
      if ((r['billedTo'] ?? '').trim() == name &&
          registryInvoiceId(r).isNotEmpty)
        registryInvoiceId(r),
  ];
}

({double from, double to, double delta, String? problem}) registryPaidChange(
  RegistryRow row,
  String raw,
) {
  final from = parseRegistryAmount(row['advanceFee'] ?? '') ?? 0;
  final to = parseRegistryAmount(raw);
  if (to == null || to < 0) {
    return (
      from: from,
      to: from,
      delta: 0,
      problem: 'Введите сумму числом, например 1 250.50',
    );
  }
  final delta = ((to - from) * 100).round() / 100;
  return (
    from: from,
    to: to,
    delta: delta,
    problem: delta < 0
        ? 'Уменьшить оплату здесь нельзя: записанные платежи не удаляются'
        : null,
  );
}

const registryStatuses = [
  'Черновик',
  'На согласовании с Клиентом',
  'Выставлен',
  'Оплачен',
  'Ольге направить',
];

const registrySystemStatuses = [
  'Черновик',
  'На согласовании с Клиентом',
  'Отправлен',
  'Выставлен',
  'Оплата в пути',
  'Частично оплачен',
  'Оплачен',
  'Ольге направить',
  'Просрочен',
  'Отменён',
];

const _legacyStatuses = ['Аннулирован'];

const _hiddenStatuses = {'попросил выставить в октябре', 'просмотрен'};

const _statusAliases = {
  'ольге направила': 'Ольге направить',
  'жду подтверждения от клиента': 'Жду подтверждения от клиента',
  'оплачен клиентом': 'Оплачен',
};

String _statusKey(String raw) => raw
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    .replaceAll(RegExp(r'\.+$'), '')
    .toLowerCase();

String normalizeRegistryStatus(String raw) {
  final value = raw
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\.+$'), '');
  if (value.isEmpty) return '';
  final text = _statusAliases[_statusKey(value)] ?? value;
  return text[0].toUpperCase() + text.substring(1);
}

List<String> registryStatusOptions(String year, List<RegistryRow> rows) {
  if (year == registrySystemYear) return registrySystemStatuses;
  final seen = <String>{};
  final out = <String>[];
  void push(String raw) {
    final v = normalizeRegistryStatus(raw);
    if (v.isEmpty || _hiddenStatuses.contains(_statusKey(v))) return;
    if (seen.add(v)) out.add(v);
  }

  registryStatuses.forEach(push);
  _legacyStatuses.forEach(push);
  for (final r in rows) {
    push(r['statusNote'] ?? '');
  }
  return out;
}

enum RegistryTone {
  empty,
  draft,
  review,
  sent,
  issued,
  transit,
  partial,
  paid,
  olga,
  overdue,
  canceled,
  legacy,
}

const _tones = {
  'Черновик': RegistryTone.draft,
  'На согласовании с Клиентом': RegistryTone.review,
  'Отправлен': RegistryTone.sent,
  'Выставлен': RegistryTone.issued,
  'Оплата в пути': RegistryTone.transit,
  'Частично оплачен': RegistryTone.partial,
  'Оплачен': RegistryTone.paid,
  'Ольге направить': RegistryTone.olga,
  'Просрочен': RegistryTone.overdue,
  'Отменён': RegistryTone.canceled,
};

RegistryTone registryToneOf(String raw) {
  final label = normalizeRegistryStatus(raw);
  if (label.isEmpty) return RegistryTone.empty;
  return _tones[label] ?? RegistryTone.legacy;
}

class RegistryFilter {
  const RegistryFilter({
    this.search = '',
    this.partners = const {},
    this.clients = const {},
    this.currencies = const {},
    this.statuses = const {},
    this.numberQuery = '',
    this.dateFrom,
    this.dateTo,
    this.months = const {},
  });

  final String search;
  final Set<String> partners;
  final Set<String> clients;
  final Set<String> currencies;
  final Set<String> statuses;
  final String numberQuery;
  final RegistryDay? dateFrom;
  final RegistryDay? dateTo;
  final Set<int> months;

  int get activeCount =>
      (partners.isEmpty ? 0 : 1) +
      (clients.isEmpty ? 0 : 1) +
      (currencies.isEmpty ? 0 : 1) +
      (statuses.isEmpty ? 0 : 1) +
      (numberQuery.trim().isEmpty ? 0 : 1) +
      (dateFrom == null && dateTo == null ? 0 : 1) +
      (months.isEmpty ? 0 : 1);

  RegistryFilter copyWith({
    String? search,
    Set<String>? partners,
    Set<String>? clients,
    Set<String>? currencies,
    Set<String>? statuses,
    String? numberQuery,
    RegistryDay? dateFrom,
    RegistryDay? dateTo,
    bool clearDates = false,
    Set<int>? months,
  }) => RegistryFilter(
    search: search ?? this.search,
    partners: partners ?? this.partners,
    clients: clients ?? this.clients,
    currencies: currencies ?? this.currencies,
    statuses: statuses ?? this.statuses,
    numberQuery: numberQuery ?? this.numberQuery,
    dateFrom: clearDates ? null : (dateFrom ?? this.dateFrom),
    dateTo: clearDates ? null : (dateTo ?? this.dateTo),
    months: months ?? this.months,
  );

  RegistryFilter cleared() => RegistryFilter(search: search);
}

List<RegistryRow> filterRegistryRows(
  List<RegistryRow> rows,
  RegistryFilter f,
  List<String> searchKeys,
) {
  final search = f.search.trim().toLowerCase();
  final partners = {
    for (final p in f.partners)
      for (final code in registryPartnerCodes(p)) code.toUpperCase(),
  };
  final clients = {
    for (final c in f.clients)
      if (c.trim().isNotEmpty) c.trim().toLowerCase(),
  };
  final currencies = {
    for (final c in f.currencies)
      if (c.trim().isNotEmpty) c.trim().toUpperCase(),
  };
  final statuses = {
    for (final s in f.statuses)
      if (normalizeRegistryStatus(s).isNotEmpty) normalizeRegistryStatus(s),
  };
  final number = f.numberQuery.trim().toLowerCase();

  return rows.where((row) {
    if (search.isNotEmpty &&
        !searchKeys.any((k) => (row[k] ?? '').toLowerCase().contains(search))) {
      return false;
    }
    if (partners.isNotEmpty &&
        !registryPartnerCodes(
          row['partner'] ?? '',
        ).any((code) => partners.contains(code.toUpperCase()))) {
      return false;
    }
    if (clients.isNotEmpty &&
        !clients.contains((row['billedTo'] ?? '').trim().toLowerCase())) {
      return false;
    }
    if (currencies.isNotEmpty &&
        !currencies.contains((row['currency'] ?? '').trim().toUpperCase())) {
      return false;
    }
    if (statuses.isNotEmpty) {
      final label = normalizeRegistryStatus(row['statusNote'] ?? '');
      if (label.isEmpty || !statuses.contains(label)) return false;
    }
    if (number.isNotEmpty) {
      final seq = (row['seqNo'] ?? '').toLowerCase();
      final no = (row['clientNumber'] ?? '').toLowerCase();
      if (!seq.contains(number) && !no.contains(number)) return false;
    }
    if (f.dateFrom != null || f.dateTo != null || f.months.isNotEmpty) {
      final issued = parseRegistryDay(row['issueDate'] ?? '');
      if (issued == null) return false;
      if (f.dateFrom != null && issued.stamp < f.dateFrom!.stamp) return false;
      if (f.dateTo != null && issued.stamp > f.dateTo!.stamp) return false;
      if (f.months.isNotEmpty && !f.months.contains(issued.month)) {
        return false;
      }
    }
    return true;
  }).toList();
}

List<String> registryPartnerOptions(List<RegistryRow> rows) {
  final byKey = <String, String>{};
  for (final row in rows) {
    for (final code in registryPartnerCodes(row['partner'] ?? '')) {
      byKey.putIfAbsent(code.toUpperCase(), () => code);
    }
  }
  return byKey.values.toList()..sort();
}

List<String> registryClientOptions(List<RegistryRow> rows) {
  final byKey = <String, String>{};
  for (final r in rows) {
    final name = (r['billedTo'] ?? '').trim();
    if (name.isEmpty) continue;
    byKey.putIfAbsent(name.toLowerCase(), () => name);
  }
  return byKey.values.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
}

List<String> registryCurrencyOptions(List<RegistryRow> rows) {
  final set = <String>{
    for (final r in rows)
      if ((r['currency'] ?? '').trim().isNotEmpty)
        r['currency']!.trim().toUpperCase(),
  };
  return set.toList()..sort();
}

class CurrencyTotal {
  const CurrencyTotal(this.currency, this.amount, this.count);

  final String currency;
  final double amount;
  final int count;
}

List<CurrencyTotal> registryTotalsByCurrency(List<RegistryRow> rows) {
  final sums = <String, double>{};
  final counts = <String, int>{};
  for (final r in rows) {
    final amount = parseRegistryAmount(r['amount'] ?? '');
    final code = registryCurrencyCode(r['currency'] ?? '');
    if (amount == null || code.isEmpty) continue;
    sums[code] = (sums[code] ?? 0) + amount;
    counts[code] = (counts[code] ?? 0) + 1;
  }
  final out = [
    for (final e in sums.entries) CurrencyTotal(e.key, e.value, counts[e.key]!),
  ];
  out.sort((a, b) => b.count.compareTo(a.count));
  return out;
}

const ruMonths = [
  'Январь',
  'Февраль',
  'Март',
  'Апрель',
  'Май',
  'Июнь',
  'Июль',
  'Август',
  'Сентябрь',
  'Октябрь',
  'Ноябрь',
  'Декабрь',
];
