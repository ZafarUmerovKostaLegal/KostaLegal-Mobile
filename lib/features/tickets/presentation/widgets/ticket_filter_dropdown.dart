import 'package:flutter/material.dart';

import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/app_sheet.dart';

class TicketFilterOption {
  const TicketFilterOption({required this.value, required this.label});

  final String? value;
  final String label;
}

class TicketSelectionField extends StatelessWidget {
  const TicketSelectionField({
    super.key,
    required this.label,
    this.placeholder,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String? placeholder;
  final String? value;
  final List<TicketFilterOption> options;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      SizedBox(height: placeholder == null ? 6 : 8),
      TicketFilterDropdown(
        placeholder: placeholder ?? label,
        selectedValue: value,
        options: options,
        enabled: onChanged != null,
        onChanged: (value) {
          if (value != null) onChanged?.call(value);
        },
      ),
    ],
  );
}

class TicketFilterDropdown extends StatelessWidget {
  const TicketFilterDropdown({
    super.key,
    required this.placeholder,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
    this.enabled = true,
  });

  final String placeholder;
  final List<TicketFilterOption> options;
  final String? selectedValue;
  final ValueChanged<String?> onChanged;
  final bool enabled;

  String? get _label {
    for (final option in options) {
      if (option.value == selectedValue) return option.label;
    }
    return selectedValue;
  }

  Future<void> _pick(BuildContext context) async {
    final picked = await showAppActionSheet<TicketFilterOption>(
      context: context,
      title: placeholder,
      caption: 'Выбор',
      icon: Icons.checklist_outlined,
      actions: [
        for (final option in options)
          AppSheetActionItem(
            value: option,
            icon: option.value == selectedValue
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            label: option.label,
            selected: option.value == selectedValue,
          ),
      ],
    );
    if (context.mounted && picked != null) onChanged(picked.value);
  }

  @override
  Widget build(BuildContext context) => AppPickerField(
    value: _label,
    placeholder: placeholder,
    onTap: enabled ? () => _pick(context) : null,
  );
}
