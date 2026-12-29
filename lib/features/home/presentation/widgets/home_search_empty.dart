import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/i18n/app_strings.dart';

class HomeSearchEmpty extends StatelessWidget {
  const HomeSearchEmpty({super.key, required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return AppEmptyState(
      icon: Icons.search_off_rounded,
      title: strings.hubSearchEmpty,
      text: strings.hubSearchEmptyHint,
      action: FilledButton.tonal(
        onPressed: onReset,
        child: Text(strings.hubSearchReset),
      ),
    );
  }
}
