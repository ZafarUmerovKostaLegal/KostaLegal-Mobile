import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/corporate_card.dart';
import '../../domain/expense_report.dart';
import 'expense_choice_group.dart';

Future<CorporateCardFilters?> showCorporateCardFilters(
  BuildContext context,
  CorporateCardFilters filters,
) => showAppSheet<CorporateCardFilters>(
  context: context,
  builder: (_) => _CardFiltersSheet(initial: filters),
);

Future<DateTimeRange?> pickExpenseDates(
  BuildContext context,
  DateTime? from,
  DateTime? to,
) {
  final last = DateTime(DateTime.now().year + 1, 12, 31);
  final first = DateTime(2015);
  DateTime clamp(DateTime d) => d.isBefore(first)
      ? first
      : d.isAfter(last)
      ? last
      : d;
  return showAppDateRangePicker(
    context: context,
    firstDate: first,
    lastDate: last,
    initialDateRange: from == null || to == null
        ? null
        : DateTimeRange(start: clamp(from), end: clamp(to)),
  );
}

class _CardFiltersSheet extends StatefulWidget {
  const _CardFiltersSheet({required this.initial});

  final CorporateCardFilters initial;

  @override
  State<_CardFiltersSheet> createState() => _CardFiltersSheetState();
}

class _CardFiltersSheetState extends State<_CardFiltersSheet> {
  late CorporateCardFilters _filters = widget.initial;

  void _set(CorporateCardFilters filters) => setState(() => _filters = filters);

  Future<void> _pickDates() async {
    final picked = await pickExpenseDates(context, _filters.from, _filters.to);
    if (picked == null || !mounted) return;
    _set(_filters.copyWith(dates: (picked.start, picked.end)));
  }

  @override
  Widget build(BuildContext context) {
    final f = _filters;
    final dates = f.from != null || f.to != null;
    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.tune_rounded,
        caption: 'Корпоративная карта',
        title: 'Фильтры',
        subtitle: f.activeCount == 0
            ? 'Без фильтров'
            : 'Активно: ${f.activeCount}',
        trailing: TextButton(
          onPressed: f.activeCount == 0
              ? null
              : () => _set(
                  CorporateCardFilters(cardId: f.cardId, search: f.search),
                ),
          child: const Text('Сбросить'),
        ),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExpenseChoiceGroup<String?>(
            title: 'Вид расхода',
            options: {
              null: 'Все виды',
              for (final kind in corporateCardKinds) kind: kind,
              '': 'Без вида',
            },
            selected: (v) => f.kind == v,
            onTap: (v) => _set(f.copyWith(kind: () => v)),
          ),
          ExpenseChoiceGroup<String?>(
            title: 'Способ оплаты',
            options: {
              null: 'Все',
              for (final method in const ['cash', 'transfer', 'card'])
                method: corporateCardPaymentLabel(method),
            },
            selected: (v) => f.payment == v,
            onTap: (v) => _set(f.copyWith(payment: () => v)),
          ),
          ExpenseChoiceGroup<CorporateCardSort>(
            title: 'Порядок',
            options: {for (final s in CorporateCardSort.values) s: s.label},
            selected: (v) => f.sort == v,
            onTap: (v) => _set(f.copyWith(sort: v)),
          ),
          const SizedBox(height: 14),
          AppLabeledField(
            label: 'Период',
            child: AppPickerField(
              value: dates
                  ? expenseRangeLabel(
                      ExpenseReportRange(from: f.from, to: f.to),
                    )
                  : null,
              placeholder: 'За всё время',
              icon: Icons.date_range_rounded,
              onTap: _pickDates,
              onClear: dates
                  ? () => _set(f.copyWith(dates: (null, null)))
                  : null,
            ),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Показать',
        onPrimary: () => Navigator.pop(context, _filters),
      ),
    );
  }
}
