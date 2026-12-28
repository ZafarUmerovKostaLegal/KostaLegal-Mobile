import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/text/keyboard_layout.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/widgets/adaptive_controls.dart';
import '../../../core/widgets/adaptive_pickers.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/app_controls.dart';
import '../../../core/widgets/app_search_sheet.dart';
import '../../../core/widgets/app_sheet.dart';
import '../domain/entities/tt_invoice.dart';
import '../domain/tt_invoice_logic.dart';
import '../domain/tt_report_period.dart';
import 'tt_report_ui.dart';

const ttMoneyKeyboard = TextInputType.numberWithOptions(decimal: true);

typedef TtPdfPicker = Future<TtLocalPdf?> Function();

Future<TtLocalPdf?> pickTtPdf() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
  );
  final path = file?.path;
  if (file == null || path == null) return null;
  return TtLocalPdf(
    path: path,
    name: file.name,
    sizeBytes: await File(path).length(),
  );
}

Color ttInvoiceColor(TtInvoiceStatus status) => switch (status) {
  TtInvoiceStatus.draft ||
  TtInvoiceStatus.canceled ||
  TtInvoiceStatus.sendToOlga => const Color(0xFF64748B),
  TtInvoiceStatus.sent || TtInvoiceStatus.issued => ttReportBlue,
  TtInvoiceStatus.viewed => const Color(0xFF4F46E5),
  TtInvoiceStatus.partialPaid ||
  TtInvoiceStatus.clientReview ||
  TtInvoiceStatus.awaitingClient => ttReportAmber,
  TtInvoiceStatus.paid || TtInvoiceStatus.clientPaid => ttReportGreen,
  TtInvoiceStatus.overdue => ttReportRed,
};

class TtInvoiceStatusTag extends StatelessWidget {
  const TtInvoiceStatusTag(this.status, {super.key});

  final TtInvoiceStatus status;

  @override
  Widget build(BuildContext context) =>
      AppTag(label: status.label, color: ttInvoiceColor(status), dot: true);
}

bool _matches(String query, Iterable<String> fields) {
  final variants = searchVariants(query);
  return variants.isEmpty || fields.any((f) => matchesSearch(f, variants));
}

Future<TtInvoiceClient?> pickTtInvoiceClient(
  BuildContext context, {
  required List<TtInvoiceClient> clients,
  String selected = '',
}) => showAppSearchSheet<TtInvoiceClient>(
  context: context,
  title: 'Клиент',
  icon: Icons.business_outlined,
  searchHint: 'Название клиента',
  emptyText: 'Клиенты не найдены',
  search: (query) => [
    for (final c in clients)
      if (_matches(query, [c.name])) c,
  ],
  itemBuilder: (_, client, onTap) => AppSheetAction(
    icon: Icons.business_outlined,
    label: client.name,
    hint: client.archived ? 'в архиве' : null,
    selected: client.id == selected,
    trailing: client.id == selected ? null : const SizedBox.shrink(),
    onTap: onTap,
  ),
);

Future<TtInvoiceProject?> pickTtInvoiceProject(
  BuildContext context, {
  required TtInvoiceDirectory directory,
  String clientId = '',
  String selected = '',
}) {
  final projects = directory.projectsOf(clientId);
  final names = {for (final c in directory.clients) c.id: c.name};
  return showAppSearchSheet<TtInvoiceProject>(
    context: context,
    title: 'Проект',
    subtitle: clientId.isEmpty ? null : names[clientId],
    icon: Icons.folder_outlined,
    searchHint: clientId.isEmpty ? 'Проект или клиент' : 'Название проекта',
    emptyText: 'Проекты не найдены',
    search: (query) => [
      for (final p in projects)
        if (_matches(query, [p.name, p.code, names[p.clientId] ?? ''])) p,
    ],
    itemBuilder: (_, project, onTap) {
      final hint = [
        if (clientId.isEmpty) names[project.clientId] ?? '',
        project.code,
        if (project.closed) 'закрыт',
      ].where((s) => s.isNotEmpty).join(' · ');
      return AppSheetAction(
        icon: Icons.folder_outlined,
        label: project.name,
        hint: hint.isEmpty ? null : hint,
        selected: project.id == selected,
        trailing: project.id == selected ? null : const SizedBox.shrink(),
        onTap: onTap,
      );
    },
  );
}

Future<String?> pickTtDate(
  BuildContext context, {
  required String initial,
  String first = '',
  String? help,
}) async {
  final from = ttParseIsoDate(first) ?? DateTime(2000);
  final last = DateTime(2100, 12, 31);
  final start = ttParseIsoDate(initial) ?? DateTime.now();
  final picked = await showAppDatePicker(
    context: context,
    initialDate: start.isBefore(from) ? from : start,
    firstDate: from,
    lastDate: last,
    helpText: help,
  );
  return picked == null ? null : ttIsoDate(picked);
}

class TtDateField extends StatelessWidget {
  const TtDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.first = '',
  });

  final String label;
  final String value;
  final String first;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => AppLabeledField(
    label: label,
    child: AppPickerField(
      value: value.isEmpty ? null : ttFormatShortIso(value, withYear: true),
      placeholder: 'Выбрать',
      icon: Icons.calendar_today_outlined,
      onTap: () async {
        final picked = await pickTtDate(
          context,
          initial: value,
          first: first,
          help: label,
        );
        if (picked != null) onChanged(picked);
      },
    ),
  );
}

class TtInfoRow extends StatelessWidget {
  const TtInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.color,
    this.strong = false,
  });

  final String label;
  final String value;
  final Color? color;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                color: strong ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: strong ? 15 : 13.5,
                fontWeight: FontWeight.w700,
                color: color ?? scheme.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TtNotice extends StatelessWidget {
  const TtNotice({
    super.key,
    required this.title,
    this.text,
    this.color = ttReportAmber,
    this.icon = Icons.info_outline_rounded,
    this.action,
  });

  final String title;
  final String? text;
  final Color color;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final ink = context.readableInk(color);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, size: 20, color: ink),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                if (text case final body?) ...[
                  const SizedBox(height: 4),
                  AppHint(body),
                ],
                if (action case final button?) ...[
                  const SizedBox(height: 8),
                  button,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TtToggle extends StatelessWidget {
  const TtToggle({
    super.key,
    required this.title,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String hint;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    value: value,
    onChanged: onChanged,
    title: Text(
      title,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    ),
    subtitle: AppHint(hint),
  );
}

class TtUnpaidNotice extends StatelessWidget {
  const TtUnpaidNotice(this.expenses, {super.key, this.project = ''});

  static const _limit = 5;

  final List<TtBlockingExpense> expenses;
  final String project;

  @override
  Widget build(BuildContext context) => TtNotice(
    color: ttReportRed,
    icon: Icons.block_rounded,
    title: project.isEmpty
        ? 'Сначала закройте расходы проекта: ${expenses.length}'
        : '$project: сначала закройте расходы (${expenses.length})',
    text: [
      'Счёт нельзя создать, пока возмещаемые расходы не оплачены.',
      for (final e in expenses.take(_limit))
        '• ${e.id}, ${ttExpenseStatusLabel(e.status)}'
            '${e.description.isEmpty ? '' : ' — ${e.description}'}'
            ', ${ttFormatMoney(e.amountUzs, 'UZS')}',
      if (expenses.length > _limit) '… и ещё ${expenses.length - _limit}',
    ].join('\n'),
    action: OutlinedButton(
      onPressed: () => context.push(AppRoutes.expenses),
      style: appButtonStyle,
      child: const Text('Открыть расходы'),
    ),
  );
}

class TtTotalText extends StatelessWidget {
  const TtTotalText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w800,
      color: Theme.of(context).colorScheme.onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

class TtInvoiceFooter extends StatelessWidget {
  const TtInvoiceFooter({
    super.key,
    required this.total,
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final Widget total;
  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppHint('Итого'),
                    FittedBox(fit: BoxFit.scaleDown, child: total),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: busy ? null : onPressed,
                  style: appButtonStyle.merge(
                    FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  ),
                  child: busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: AppSpinner(strokeWidth: 2),
                        )
                      : Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
