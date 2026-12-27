import 'package:flutter/material.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/corr_logic.dart';
import '../../domain/corr_models.dart';
import '../../domain/corr_repository.dart';
import '../corr_ui.dart';

class CorrFilterSheet extends StatefulWidget {
  const CorrFilterSheet({
    super.key,
    required this.filter,
    required this.repository,
    required this.showPartner,
  });

  final CorrFilter filter;
  final CorrRepository repository;
  final bool showPartner;

  @override
  State<CorrFilterSheet> createState() => _CorrFilterSheetState();
}

class _CorrFilterSheetState extends State<CorrFilterSheet> {
  late final Set<CorrDocType> _types = {...widget.filter.types};
  late CorrPerson? _partner = widget.filter.partner;
  late CorrPerson? _responsible = widget.filter.responsible;
  late DateTime? _from = widget.filter.from;
  late DateTime? _to = widget.filter.to;

  Future<DateTime?> _pickDay(DateTime? value) {
    final today = DateTime.now();
    return showAppDatePicker(
      context: context,
      initialDate: value ?? DateTime(today.year, today.month, today.day),
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year + 1, 12, 31),
    );
  }

  Future<void> _pickFrom() async {
    final day = await _pickDay(_from ?? _to);
    if (day == null || !mounted) return;
    setState(() {
      _from = day;
      if (_to?.isBefore(day) ?? false) _to = day;
    });
  }

  Future<void> _pickTo() async {
    final day = await _pickDay(_to ?? _from);
    if (day == null || !mounted) return;
    setState(() {
      _to = day;
      if (_from?.isAfter(day) ?? false) _from = day;
    });
  }

  @override
  Widget build(BuildContext context) => AppSheetLayout(
    bodyPadding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
    header: const AppSheetHeader(
      icon: Icons.tune_rounded,
      title: 'Фильтр писем',
    ),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showPartner)
          AppLabeledField(
            label: 'Партнёр',
            child: CorrPersonField(
              title: 'Партнёр',
              placeholder: 'Все партнёры',
              value: _partner,
              load: widget.repository.partners,
              clearable: true,
              onChanged: (person) => setState(() => _partner = person),
            ),
          ),
        AppLabeledField(
          label: 'Ответственный',
          child: CorrPersonField(
            title: 'Ответственный',
            placeholder: 'Все сотрудники',
            value: _responsible,
            load: widget.repository.colleagues,
            clearable: true,
            onChanged: (person) => setState(() => _responsible = person),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: AppLabeledField(
                label: 'Дата с',
                child: AppPickerField(
                  value: _from == null ? null : corrDate(_from),
                  placeholder: 'Любая',
                  icon: Icons.calendar_month_outlined,
                  onTap: _pickFrom,
                  onClear: () => setState(() => _from = null),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppLabeledField(
                label: 'Дата по',
                child: AppPickerField(
                  value: _to == null ? null : corrDate(_to),
                  placeholder: 'Любая',
                  icon: Icons.calendar_month_outlined,
                  onTap: _pickTo,
                  onClear: () => setState(() => _to = null),
                ),
              ),
            ),
          ],
        ),
        AppLabeledField(
          label: 'Тип документа',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final type in CorrDocType.selectable)
                FilterChip(
                  label: Text(type.label),
                  selected: _types.contains(type),
                  visualDensity: VisualDensity.compact,
                  onSelected: (on) => setState(
                    () => on ? _types.add(type) : _types.remove(type),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
    footer: AppSheetFooterButtons(
      secondaryLabel: 'Сбросить',
      onSecondary: () => Navigator.pop(context, const CorrFilter()),
      primaryLabel: 'Показать',
      onPrimary: () => Navigator.pop(
        context,
        CorrFilter(
          types: _types,
          partner: _partner,
          responsible: _responsible,
          from: _from,
          to: _to,
        ),
      ),
    ),
  );
}
