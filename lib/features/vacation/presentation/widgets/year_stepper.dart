import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';

class YearStepper extends StatelessWidget {
  const YearStepper({super.key, required this.year, required this.onChanged});

  final int year;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppToolButton(
        icon: Icons.chevron_left_rounded,
        tooltip: 'Предыдущий год',
        onPressed: () => onChanged(year - 1),
      ),
      Expanded(
        child: Text(
          '$year год',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      AppToolButton(
        icon: Icons.chevron_right_rounded,
        tooltip: 'Следующий год',
        onPressed: () => onChanged(year + 1),
      ),
    ],
  );
}
