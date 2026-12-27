import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../domain/timesheet_dates.dart';
import '../tt_palette.dart';
import 'timesheet_layout_density.dart';

const double _kButtonSize = 40;

class TimesheetToolbar extends StatefulWidget {
  const TimesheetToolbar({
    super.key,
    required this.anchorDate,
    required this.viewMode,
    required this.onShift,
    required this.onPickDate,
    required this.searchController,
    required this.billableOnly,
    required this.onBillableOnlyChanged,
  });

  final DateTime anchorDate;
  final TimesheetViewMode viewMode;
  final ValueChanged<int> onShift;
  final VoidCallback onPickDate;
  final TextEditingController searchController;
  final bool billableOnly;
  final ValueChanged<bool> onBillableOnlyChanged;

  @override
  State<TimesheetToolbar> createState() => _TimesheetToolbarState();
}

class _TimesheetToolbarState extends State<TimesheetToolbar> {
  final _focus = FocusNode();
  late bool _searching = widget.searchController.text.isNotEmpty;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _openSearch() {
    setState(() => _searching = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _closeSearch() {
    widget.searchController.clear();
    _focus.unfocus();
    setState(() => _searching = false);
  }

  @override
  Widget build(BuildContext context) {
    final side = switch (TimesheetLayoutDensity.of(context)) {
      TimesheetDensity.tiny => 8.0,
      TimesheetDensity.compact => 10.0,
      TimesheetDensity.comfortable => 12.0,
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(side, 0, side, 6),
      child: SizedBox(
        height: _kButtonSize,
        child: Row(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: _searching
                    ? _SearchField(
                        key: const ValueKey('search'),
                        controller: widget.searchController,
                        focusNode: _focus,
                        onClose: _closeSearch,
                      )
                    : _DateNavigator(
                        key: const ValueKey('date'),
                        title: TimesheetDates.formatNavTitle(
                          widget.anchorDate,
                          widget.viewMode,
                        ),
                        onShift: widget.onShift,
                        onPickDate: widget.onPickDate,
                      ),
              ),
            ),
            if (!_searching) ...[
              const SizedBox(width: 6),
              _ToolButton(
                icon: Icons.search_rounded,
                tooltip: 'Поиск по записям',
                onTap: _openSearch,
              ),
            ],
            const SizedBox(width: 6),
            _ToolButton(
              icon: widget.billableOnly
                  ? Icons.paid_rounded
                  : Icons.paid_outlined,
              tooltip: 'Только billable',
              selected: widget.billableOnly,
              onTap: () => widget.onBillableOnlyChanged(!widget.billableOnly),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateNavigator extends StatelessWidget {
  const _DateNavigator({
    super.key,
    required this.title,
    required this.onShift,
    required this.onPickDate,
  });

  final String title;
  final ValueChanged<int> onShift;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.ttBorder),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Row(
          children: [
            _Arrow(
              icon: Icons.chevron_left_rounded,
              tooltip: 'Назад',
              onTap: () => onShift(-1),
            ),
            Expanded(
              child: Tooltip(
                message: 'Выбрать дату',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onPickDate,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        title,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: scheme.ttTextStrong,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _Arrow(
              icon: Icons.chevron_right_rounded,
              tooltip: 'Вперёд',
              onTap: () => onShift(1),
            ),
          ],
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: _kButtonSize,
          height: _kButtonSize,
          child: AppIcon(
            icon,
            size: 22,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: selected ? scheme.ttAccentSoft : scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: selected ? scheme.ttAccentBorder : scheme.ttBorder,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox(
              width: _kButtonSize,
              height: _kButtonSize,
              child: AppIcon(
                icon,
                size: 20,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color),
    );
    return TextField(
      controller: controller,
      focusNode: focusNode,
      textInputAction: TextInputAction.search,
      textAlignVertical: TextAlignVertical.center,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: scheme.ttTextStrong,
      ),
      decoration: InputDecoration(
        hintText: 'Поиск по записям…',
        hintStyle: TextStyle(fontSize: 14, color: scheme.ttTextMuted),
        prefixIcon: const AppIcon(Icons.search_rounded, size: 20),
        prefixIconConstraints: const BoxConstraints(
          minWidth: _kButtonSize,
          minHeight: _kButtonSize,
        ),
        suffixIcon: IconButton(
          tooltip: 'Закрыть поиск',
          padding: EdgeInsets.zero,
          onPressed: onClose,
          icon: const AppIcon(Icons.close_rounded, size: 18),
        ),
        suffixIconConstraints: const BoxConstraints.tightFor(
          width: _kButtonSize,
          height: _kButtonSize,
        ),
        isDense: true,
        filled: true,
        fillColor: scheme.surface,
        contentPadding: EdgeInsets.zero,
        enabledBorder: border(scheme.ttBorder),
        focusedBorder: border(scheme.primary),
      ),
    );
  }
}
