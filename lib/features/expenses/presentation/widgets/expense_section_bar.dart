import 'package:flutter/material.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';

import '../../domain/entities/expense_sections.dart';
import '../expense_ui.dart';

class ExpenseSectionBar extends StatefulWidget {
  const ExpenseSectionBar({
    super.key,
    required this.sections,
    required this.selected,
    required this.onSelected,
    this.approvalsCount,
    this.enabled = true,
  });

  final List<ExpenseSection> sections;
  final ExpenseSection selected;
  final ValueChanged<ExpenseSection> onSelected;
  final int? approvalsCount;
  final bool enabled;

  @override
  State<ExpenseSectionBar> createState() => _ExpenseSectionBarState();
}

class _ExpenseSectionBarState extends State<ExpenseSectionBar> {
  final _keys = <ExpenseSection, GlobalKey>{};

  @override
  void didUpdateWidget(covariant ExpenseSectionBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) _reveal();
  }

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _keys[widget.selected]?.currentContext;
      if (context == null || !mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: PageInsets.horizontal(context),
        child: Row(
          children: [
            for (final (i, section) in widget.sections.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              _SectionPill(
                key: _keys.putIfAbsent(section, GlobalKey.new),
                section: section,
                selected: section == widget.selected,
                count: section == ExpenseSection.approvals
                    ? widget.approvalsCount
                    : null,
                onTap: widget.enabled ? () => widget.onSelected(section) : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionPill extends StatelessWidget {
  const _SectionPill({
    super.key,
    required this.section,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final ExpenseSection section;
  final bool selected;
  final int? count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    final bg = selected ? scheme.primary : scheme.surface;
    return Semantics(
      selected: selected,
      button: true,
      label: section.title,
      child: Material(
        color: bg,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(
                  expenseSectionIcon(section),
                  size: 18,
                  color: selected ? fg : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 7),
                Text(
                  section.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
                if (count != null && count! > 0) ...[
                  const SizedBox(width: 7),
                  Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? scheme.onPrimary : scheme.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      count! > 99 ? '99+' : '$count',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? scheme.primary : scheme.onError,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
