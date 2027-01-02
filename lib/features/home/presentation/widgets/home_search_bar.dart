import 'package:flutter/material.dart';

import '../../../../core/i18n/app_strings.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_toolbar_scaffold.dart';

const double kHomeSearchBarHeight = 72;

class HomeSearchBar extends StatelessWidget {
  const HomeSearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.filterActive,
    required this.onChanged,
    required this.onSubmitted,
    required this.onFilter,
    this.onCreate,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool filterActive;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onFilter;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return AppBottomToolbar(
      child: AppToolbarRow(
        search: AppSearchField(
          controller: controller,
          focusNode: focusNode,
          hint: strings.hubSearchHint,
          clearTooltip: strings.hubSearchClear,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
        ),
        actions: [
          AppToolButton(
            icon: Icons.tune_rounded,
            tooltip: strings.hubFilter,
            badge: filterActive ? 1 : 0,
            onPressed: onFilter,
          ),
          if (onCreate != null)
            AppToolButton(
              icon: Icons.add_rounded,
              tooltip: strings.hubCreate,
              filled: true,
              onPressed: onCreate,
            ),
        ],
      ),
    );
  }
}
