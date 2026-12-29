import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/invoice_registry.dart';
import '../accounting_ui.dart';

class RegistryRowCard extends StatelessWidget {
  const RegistryRowCard({
    super.key,
    required this.year,
    required this.row,
    required this.onTap,
  });

  final String year;
  final RegistryRow row;
  final VoidCallback onTap;

  String _v(String key) => registryCellValue(year, row, key).trim();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final checklist = year == registryChecklistYear;
    final seq = _v('seqNo');
    final client = _v('billedTo');
    final number = _v('clientNumber');
    final status = row['statusNote'] ?? '';
    final amount = _v('amount');
    final currency = _v('currency');
    final code = registryCurrencyCode(currency);
    final usd = code.isEmpty || code == 'USD' ? '' : _v(registryUsdColumn);
    final note = checklist
        ? _v('comments')
        : (year == registrySystemYear ? _v('partnerNote') : _v('details'));
    final issued = _v('issueDate');
    final partner = _v('partner');
    final balance = _v('balance');
    final hasBalance =
        balance.isNotEmpty && (parseRegistryAmount(balance) ?? 0).abs() > 0.009;

    final meta = [
      if (issued.isNotEmpty) issued,
      if (partner.isNotEmpty) partner,
      if (number.isNotEmpty && number != seq) number,
    ];

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      seq.isEmpty ? '' : '№ $seq',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (!checklist)
                    Flexible(
                      flex: 4,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: RegistryStatusChip(status: status, dense: true),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      client.isEmpty ? 'Клиент не указан' : client,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (amount.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$amount ${code.isEmpty ? currency : code}'.trim(),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (hasBalance)
                          Text(
                            'Остаток $balance',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (usd.isNotEmpty && usd != '—')
                          Text(
                            '≈ \$$usd',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
              if (registryStalePdf(row).isNotEmpty) ...[
                const SizedBox(height: 6),
                AppTag(
                  label: 'В PDF старая сумма',
                  icon: Icons.warning_amber_rounded,
                  color: scheme.error,
                ),
              ],
              if (note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (meta.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    AppIcon(
                      Icons.event_outlined,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        meta.join('  ·  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<T?> showRegistryRowSheet<T>(
  BuildContext context, {
  required String year,
  required RegistryRow row,
  required List<RegistryColumn> columns,
  List<AppSheetActionItem<T>> actions = const [],
}) {
  return showAppSheet<T>(
    context: context,
    builder: (_) => _RowDetails<T>(
      year: year,
      row: row,
      columns: columns,
      actions: actions,
    ),
  );
}

const _moneyLabels = {
  'amount': 'Сумма',
  registryUsdColumn: 'В долларах',
  'balance': 'Остаток',
};

const _headerKeys = {'billedTo', 'seqNo', 'statusNote', 'invoicePdf'};

class _RowDetails<T> extends StatelessWidget {
  const _RowDetails({
    required this.year,
    required this.row,
    required this.columns,
    required this.actions,
  });

  final String year;
  final RegistryRow row;
  final List<RegistryColumn> columns;
  final List<AppSheetActionItem<T>> actions;

  String _shown(String key, String value) {
    if (year != registrySystemYear || key != 'advanceFee') return value;
    final parts = splitRegistryMoney(row, value);
    if (parts.isEmpty) return value;
    return [
      value,
      for (final part in parts)
        '${part.partner}: ${formatRegistryAmount(part.amount)}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final client = registryCellValue(year, row, 'billedTo').trim();
    final seq = registryCellValue(year, row, 'seqNo').trim();
    final status = row['statusNote'] ?? '';
    final fields = [
      for (final c in columns)
        if (!_headerKeys.contains(c.key))
          if (registryCellValue(year, row, c.key).trim() case final v
              when v.isNotEmpty)
            (c, v),
    ];
    final money = [
      for (final f in fields)
        if (isRegistryMoneyKey(f.$1.key)) f,
    ];
    final rest = [
      for (final f in fields)
        if (!isRegistryMoneyKey(f.$1.key)) f,
    ];
    final pdf = (row['pdfFileName'] ?? '').trim();
    final currency = registryCurrencyCode(row['currency'] ?? '');

    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.receipt_long_outlined,
        caption: [
          registrySheetName(year),
          if (seq.isNotEmpty) '№ $seq',
        ].join(' · '),
        title: client.isEmpty ? 'Клиент не указан' : client,
        trailing: year == registryChecklistYear
            ? null
            : RegistryStatusChip(status: status, dense: true),
        onClose: () => Navigator.of(context).maybePop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final a in actions)
            AppSheetAction(
              icon: a.icon,
              label: a.label,
              hint: a.hint,
              emphasize: a.emphasize,
              onTap: () => Navigator.of(context).pop(a.value),
            ),
          if (actions.isNotEmpty) const SizedBox(height: 10),
          if (registryStalePdf(row) case final text when text.isNotEmpty) ...[
            AppHint(text, error: true),
            const SizedBox(height: 10),
          ],
          if (money.isNotEmpty) ...[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < money.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _MoneyTile(
                        label:
                            _moneyLabels[money[i].$1.key] ?? money[i].$1.label,
                        value: money[i].$2,
                        unit: money[i].$1.key == registryUsdColumn
                            ? 'USD'
                            : currency,
                        danger: money[i].$1.key == 'balance',
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (rest.isNotEmpty)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < rest.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: scheme.outlineVariant.withValues(alpha: 0.6),
                      ),
                    _FieldRow(
                      label: rest[i].$1.label,
                      value: _shown(rest[i].$1.key, rest[i].$2),
                    ),
                  ],
                ],
              ),
            ),
          if (pdf.isNotEmpty) ...[
            const SizedBox(height: 12),
            AppSheetAction(
              icon: Icons.picture_as_pdf_outlined,
              label: pdf,
              hint: actions.isEmpty
                  ? 'PDF доступен в веб-версии'
                  : 'PDF можно скачать в карточке счёта',
              enabled: false,
              onTap: () {},
              trailing: const SizedBox.shrink(),
            ),
          ],
          if (fields.isEmpty && pdf.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Остальные поля не заполнены',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          const SizedBox(height: 10),
          Text(
            'Удерживайте поле, чтобы скопировать значение',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      footer: const AppSheetCancelButton(label: 'Закрыть'),
    );
  }
}

void _copy(BuildContext context, String label, String value) {
  Clipboard.setData(ClipboardData(text: value));
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('«$label» скопировано')));
}

class _MoneyTile extends StatelessWidget {
  const _MoneyTile({
    required this.label,
    required this.value,
    required this.unit,
    this.danger = false,
  });

  final String label;
  final String value;
  final String unit;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = danger ? scheme.error : scheme.primary;
    return Material(
      color: accent.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accent.withValues(alpha: 0.18)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onLongPress: () => _copy(context, label, value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: danger ? scheme.error : scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (unit.isNotEmpty && value != '—')
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onLongPress: () => _copy(context, label, value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                height: 1.35,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
