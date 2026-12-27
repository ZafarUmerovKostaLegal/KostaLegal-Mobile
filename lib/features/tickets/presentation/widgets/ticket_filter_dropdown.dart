import 'package:flutter/material.dart';

import '../../../../core/platform/app_platform.dart';
import '../../../../core/widgets/app_icon.dart';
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

class TicketFilterDropdown extends StatefulWidget {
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

  @override
  State<TicketFilterDropdown> createState() => _TicketFilterDropdownState();
}

class _TicketFilterDropdownState extends State<TicketFilterDropdown> {
  final MenuController _controller = MenuController();

  String get _display {
    if (widget.selectedValue == null) return widget.placeholder;
    for (final o in widget.options) {
      if (o.value == widget.selectedValue) return o.label;
    }
    return widget.selectedValue!;
  }

  Future<void> _pick() async {
    final picked = await showAppActionSheet<TicketFilterOption>(
      context: context,
      title: widget.placeholder,
      caption: 'Выбор',
      icon: Icons.checklist_outlined,
      actions: [
        for (final option in widget.options)
          AppSheetActionItem(
            value: option,
            icon: option.value == widget.selectedValue
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            label: option.label,
            selected: option.value == widget.selectedValue,
          ),
      ],
    );
    if (mounted && picked != null) widget.onChanged(picked.value);
  }

  void _toggle(MenuController controller) {
    if (AppPlatform.isCupertino) {
      _pick();
    } else if (controller.isOpen) {
      controller.close();
    } else {
      controller.open();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = widget.selectedValue != null;
    const accent = Color(0xFF4F46E5);

    return MenuAnchor(
      controller: _controller,
      alignmentOffset: const Offset(0, 6),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(scheme.surface),
        elevation: const WidgetStatePropertyAll(12),
        shadowColor: WidgetStatePropertyAll(
          Colors.black.withValues(alpha: 0.12),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: scheme.outlineVariant),
          ),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 6),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(180, 0)),
        maximumSize: const WidgetStatePropertyAll(Size(280, 320)),
      ),
      builder: (context, controller, _) {
        final open = controller.isOpen;
        return Material(
          color: open || active
              ? Color.lerp(accent, scheme.surface, 0.94)!
              : Color.lerp(
                  scheme.surfaceContainerHighest,
                  scheme.surface,
                  0.55,
                )!,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: widget.enabled ? () => _toggle(controller) : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: open
                      ? accent.withValues(alpha: 0.45)
                      : scheme.outlineVariant,
                ),
                boxShadow: open
                    ? [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.12),
                          blurRadius: 0,
                          spreadRadius: 2,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _display,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: active || open
                            ? scheme.onSurface
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    child: AppIcon(
                      Icons.expand_more_rounded,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      menuChildren: [
        for (final option in widget.options)
          _FilterMenuItem(
            label: option.label,
            selected: option.value == widget.selectedValue,
            onTap: () {
              widget.onChanged(option.value);
              _controller.close();
            },
          ),
      ],
    );
  }
}

class _FilterMenuItem extends StatelessWidget {
  const _FilterMenuItem({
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
    const accent = Color(0xFF4F46E5);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Material(
        color: selected
            ? Color.lerp(accent, scheme.surface, 0.88)!
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? accent : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
