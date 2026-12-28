import 'package:flutter/material.dart';

import '../widgets/app_controls.dart';
import 'office_text.dart';

class PlainTextView extends StatelessWidget {
  const PlainTextView({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: SelectableText(
      text,
      style: const TextStyle(fontSize: 14, height: 1.45),
    ),
  );
}

class OfficeView extends StatefulWidget {
  const OfficeView({super.key, required this.parts});

  final List<OfficePart> parts;

  @override
  State<OfficeView> createState() => _OfficeViewState();
}

class _OfficeViewState extends State<OfficeView> {
  int _part = 0;

  @override
  Widget build(BuildContext context) {
    final parts = widget.parts;
    final rows = parts.isEmpty ? const <List<String>>[] : parts[_part].rows;
    final columns = rows.fold(
      0,
      (max, row) => row.length > max ? row.length : max,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: AppHint(
            rows.length >= officeRowLimit
                ? 'Упрощённый просмотр: текст без оформления, показано начало'
                : 'Упрощённый просмотр: текст без оформления',
          ),
        ),
        if (parts.length > 1)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final (index, part) in parts.indexed)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(part.title),
                      selected: index == _part,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _part = index),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: rows.isEmpty
              ? const Center(child: AppHint('Здесь пусто'))
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = columns > 3;
                    final list = ListView.builder(
                      key: ValueKey(_part),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: rows.length,
                      itemBuilder: (context, index) =>
                          _row(context, rows[index], wide ? columns : 0),
                    );
                    if (!wide) return SelectionArea(child: list);
                    final width = 32 + columns * 140.0;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: width > constraints.maxWidth
                            ? width
                            : constraints.maxWidth,
                        child: list,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, List<String> cells, int columns) {
    const style = TextStyle(fontSize: 14, height: 1.45);
    if (cells.length == 1 && columns == 0) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(cells.single, style: style),
      );
    }
    final line = BorderSide(
      color: Theme.of(context).colorScheme.outlineVariant,
    );
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: line)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < (columns == 0 ? cells.length : columns); i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 6, 8, 6),
                child: Text(
                  i < cells.length ? cells[i] : '',
                  style: style.copyWith(fontSize: 13),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
