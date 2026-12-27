import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';

class ExpenseChoiceGroup<T> extends StatelessWidget {
  const ExpenseChoiceGroup({
    super.key,
    required this.title,
    required this.options,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final Map<T, String> options;
  final bool Function(T value) selected;
  final ValueChanged<T> onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 14),
      AppSectionTitle(title),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final MapEntry(:key, :value) in options.entries)
            ChoiceChip(
              label: Text(value),
              selected: selected(key),
              onSelected: (_) => onTap(key),
            ),
        ],
      ),
    ],
  );
}
