import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/adaptive_pickers.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/file_admin_logic.dart';
import '../../domain/file_logic.dart';
import '../../domain/file_models.dart';

class DocFilterSheet extends StatefulWidget {
  const DocFilterSheet({
    super.key,
    required this.filter,
    required this.documents,
  });

  final DocFilter filter;
  final List<MatterDoc> documents;

  @override
  State<DocFilterSheet> createState() => _DocFilterSheetState();
}

class _DocFilterSheetState extends State<DocFilterSheet> {
  late DocDates _dates = widget.filter.dates;
  late DayRange? _days = widget.filter.days;
  late String? _author = widget.filter.author;
  late FileKind? _kind = widget.filter.kind;

  Map<T, int> _counts<T>(T Function(MatterDoc doc) of) {
    final counts = <T, int>{};
    for (final doc in widget.documents) {
      counts.update(of(doc), (count) => count + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  Future<void> _pick(DocDates dates) async {
    if (dates != DocDates.custom) {
      setState(() => _dates = dates);
      return;
    }
    final now = DateTime.now();
    final days = _days;
    final range = await showAppDateRangePicker(
      context: context,
      initialDateRange: days == null
          ? null
          : DateTimeRange(start: days.from, end: days.to),
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (range == null || !mounted) return;
    setState(() {
      _dates = dates;
      _days = (from: range.start, to: range.end);
    });
  }

  String _dateLabel(DocDates dates) {
    final days = _days;
    if (dates != DocDates.custom || _dates != dates || days == null) {
      return dates.label;
    }
    final format = DateFormat('dd.MM.yy');
    return '${format.format(days.from)} – ${format.format(days.to)}';
  }

  Widget _chip(String label, {required bool on, required VoidCallback onTap}) =>
      ChoiceChip(
        label: Text(label),
        selected: on,
        showCheckmark: false,
        onSelected: (_) => onTap(),
      );

  Widget _group(String title, List<Widget> chips) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionTitle(title),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final authors = _counts((doc) => doc.created.name);
    final kinds = _counts((doc) => doc.kind);
    final names = {...authors.keys, ?_author}.toList()..sort(compareFileNames);
    final shown = {...kinds.keys, ?_kind}.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    return AppSheetLayout(
      header: const AppSheetHeader(
        icon: Icons.filter_list_rounded,
        title: 'Фильтры',
      ),
      body: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _group('Дата', [
              for (final dates in DocDates.values)
                _chip(
                  _dateLabel(dates),
                  on: _dates == dates,
                  onTap: () => _pick(dates),
                ),
            ]),
            const AppHint(
              'Для писем — дата письма, для остальных файлов — дата загрузки',
            ),
            const SizedBox(height: 16),
            _group('Загрузил', [
              _chip(
                'Все сотрудники',
                on: _author == null,
                onTap: () => setState(() => _author = null),
              ),
              for (final name in names)
                _chip(
                  '${name.isEmpty ? '—' : name} · ${authors[name] ?? 0}',
                  on: _author == name,
                  onTap: () => setState(() => _author = name),
                ),
            ]),
            _group('Тип', [
              _chip(
                'Все типы',
                on: _kind == null,
                onTap: () => setState(() => _kind = null),
              ),
              for (final kind in shown)
                _chip(
                  '${kind.label} · ${kinds[kind] ?? 0}',
                  on: _kind == kind,
                  onTap: () => setState(() => _kind = kind),
                ),
            ]),
          ],
        ),
      ),
      footer: AppSheetFooterButtons(
        primaryLabel: 'Применить',
        onPrimary: () => Navigator.pop(
          context,
          DocFilter(dates: _dates, days: _days, author: _author, kind: _kind),
        ),
        secondaryLabel: 'Сбросить',
        onSecondary: () => Navigator.pop(context, const DocFilter()),
      ),
    );
  }
}
