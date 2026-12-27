import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/invoice_registry.dart';
import '../accounting_ui.dart';

Future<Set<String>?> showRegistryMultiSelect(
  BuildContext context, {
  required String title,
  required List<String> options,
  required Set<String> selected,
  IconData icon = Icons.filter_list_rounded,
}) {
  return showAppSheet<Set<String>>(
    context: context,
    builder: (_) => _MultiSelect(
      title: title,
      icon: icon,
      options: options,
      initial: selected,
    ),
  );
}

class _MultiSelect extends StatefulWidget {
  const _MultiSelect({
    required this.title,
    required this.icon,
    required this.options,
    required this.initial,
  });

  final String title;
  final IconData icon;
  final List<String> options;
  final Set<String> initial;

  @override
  State<_MultiSelect> createState() => _MultiSelectState();
}

class _MultiSelectState extends State<_MultiSelect> {
  late final Set<String> _selected = {...widget.initial};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final q = _query.trim().toLowerCase();
    final list = q.isEmpty
        ? widget.options
        : widget.options.where((o) => o.toLowerCase().contains(q)).toList();
    final searchable = widget.options.length > 8;

    return AppSheetLayout(
      header: AppSheetHeader(
        icon: widget.icon,
        caption: 'Инвойсы',
        title: widget.title,
        subtitle: _selected.isEmpty
            ? 'Все значения · ${widget.options.length}'
            : 'Выбрано: ${_selected.length} из ${widget.options.length}',
        trailing: TextButton(
          onPressed: _selected.isEmpty ? null : () => setState(_selected.clear),
          child: const Text('Сбросить'),
        ),
        onClose: () => Navigator.of(context).maybePop(),
      ),
      scrollable: false,
      bodyPadding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (searchable)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: accountingFieldDecoration(
                  context,
                  hint: 'Поиск…',
                  prefixIcon: const AppIcon(Icons.search_rounded, size: 20),
                ),
              ),
            ),
          Flexible(
            child: list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      'Ничего не найдено',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final o = list[i];
                      final on = _selected.contains(o);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1),
                        child: CheckboxListTile.adaptive(
                          value: on,
                          dense: true,
                          selected: on,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          selectedTileColor: scheme.primary.withValues(
                            alpha: 0.06,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                          ),
                          checkboxShape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            o,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: on
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: on ? scheme.primary : scheme.onSurface,
                            ),
                          ),
                          onChanged: (v) => setState(
                            () => v == true
                                ? _selected.add(o)
                                : _selected.remove(o),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: _selected.isEmpty
            ? 'Показать все'
            : 'Применить (${_selected.length})',
        onPrimary: () => Navigator.of(context).pop(_selected),
      ),
    );
  }
}

Future<RegistryFilter?> showRegistryPeriodSheet(
  BuildContext context,
  RegistryFilter filter,
) {
  return showAppSheet<RegistryFilter>(
    context: context,
    builder: (_) => _PeriodSheet(initial: filter),
  );
}

class _PeriodSheet extends StatefulWidget {
  const _PeriodSheet({required this.initial});

  final RegistryFilter initial;

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  late RegistryDay? _from = widget.initial.dateFrom;
  late RegistryDay? _to = widget.initial.dateTo;
  late final Set<int> _months = {...widget.initial.months};
  late final TextEditingController _number = TextEditingController(
    text: widget.initial.numberQuery,
  );

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  bool get _hasRange => _from != null || _to != null;

  int get _active =>
      (_number.text.trim().isEmpty ? 0 : 1) +
      (_hasRange ? 1 : 0) +
      (_months.isEmpty ? 0 : 1);

  DateTime _dt(RegistryDay d) => DateTime(d.year, d.month, d.day);

  RegistryDay _rd(DateTime d) => RegistryDay(d.year, d.month, d.day);

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final range = await showAppDateRangePicker(
      context: context,
      firstDate: DateTime(2018),
      lastDate: DateTime(now.year + 2, 12, 31),
      initialDateRange: _from != null && _to != null
          ? DateTimeRange(start: _dt(_from!), end: _dt(_to!))
          : null,
      helpText: 'Дата выставления',
      saveText: 'Готово',
    );
    if (range == null || !mounted) return;
    setState(() {
      _from = _rd(range.start);
      _to = _rd(range.end);
    });
  }

  void _clearDates() => setState(() {
    _from = null;
    _to = null;
  });

  void _reset() => setState(() {
    _number.clear();
    _from = null;
    _to = null;
    _months.clear();
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = _active;

    return AppSheetLayout(
      header: AppSheetHeader(
        icon: Icons.event_note_outlined,
        caption: 'Инвойсы',
        title: 'Период и номер',
        subtitle: active == 0 ? 'Без ограничений' : 'Активно: $active',
        trailing: TextButton(
          onPressed: active == 0 ? null : _reset,
          child: const Text('Сбросить'),
        ),
        onClose: () => Navigator.of(context).maybePop(),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AccountingFieldLabel('Номер'),
          TextField(
            controller: _number,
            onChanged: (_) => setState(() {}),
            decoration: accountingFieldDecoration(
              context,
              hint: 'Номер инвойса или №',
              prefixIcon: const AppIcon(Icons.tag_rounded, size: 20),
            ),
          ),
          AccountingFieldLabel(
            'Дата выставления',
            trailing: _hasRange
                ? InkWell(
                    onTap: _clearDates,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        'Убрать даты',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _pickRange,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: accountingFieldDecoration(
                  context,
                  suffixIcon: AppIcon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                child: Text(
                  _hasRange
                      ? '${_from?.ru ?? '…'} — ${_to?.ru ?? '…'}'
                      : 'Выбрать диапазон',
                  style: _hasRange
                      ? theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        )
                      : TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                        ),
                ),
              ),
            ),
          ),
          const AccountingFieldLabel('Месяц выставления'),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.6,
            children: [
              for (var m = 1; m <= 12; m++)
                _MonthTile(
                  label: ruMonths[m - 1],
                  selected: _months.contains(m),
                  onTap: () => setState(
                    () => _months.contains(m)
                        ? _months.remove(m)
                        : _months.add(m),
                  ),
                ),
            ],
          ),
        ],
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Применить',
        onPrimary: () => Navigator.of(context).pop(
          widget.initial.copyWith(
            numberQuery: _number.text.trim(),
            dateFrom: _from,
            dateTo: _to,
            clearDates: !_hasRange,
            months: {..._months},
          ),
        ),
      ),
    );
  }
}

class _MonthTile extends StatelessWidget {
  const _MonthTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? scheme.primary.withValues(alpha: 0.08) : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected
              ? scheme.primary.withValues(alpha: 0.45)
              : scheme.outlineVariant,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? scheme.primary : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
