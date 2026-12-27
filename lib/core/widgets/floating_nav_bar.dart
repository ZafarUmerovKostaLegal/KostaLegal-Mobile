import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_icon.dart';
import '../platform/app_platform.dart';
import 'glass_surface.dart';

const double kFloatingNavBarHeight = 64;
const double _kInset = 4;
const double _kMargin = 8;
const double _kMaxWidth = 480;
const Duration _kDuration = Duration(milliseconds: 280);

class FloatingNavItem {
  const FloatingNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final int badgeCount;
}

class FloatingNavBar extends StatefulWidget {
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  }) : assert(items.length > 1);

  final List<FloatingNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  State<FloatingNavBar> createState() => _FloatingNavBarState();
}

class _FloatingNavBarState extends State<FloatingNavBar> {
  double? _drag;

  List<FloatingNavItem> get items => widget.items;
  int get selectedIndex => widget.selectedIndex;

  void _select(int index) {
    HapticFeedback.selectionClick();
    widget.onSelected(index);
  }

  void _onDrag(Offset position, double width) {
    final slot = width / items.length;
    final next = (position.dx / slot - 0.5).clamp(0.0, items.length - 1.0);
    if (_drag?.round() != next.round()) HapticFeedback.selectionClick();
    setState(() => _drag = next);
  }

  void _onDragEnd() {
    final target = _drag?.round();
    setState(() => _drag = null);
    if (target != null && target != selectedIndex) widget.onSelected(target);
  }

  Widget _draggable(Widget child) {
    if (!AppPlatform.isCupertino) return child;
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        onHorizontalDragUpdate: (details) =>
            _onDrag(details.localPosition, constraints.maxWidth),
        onHorizontalDragEnd: (_) => _onDragEnd(),
        onHorizontalDragCancel: _onDragEnd,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        const Positioned.fill(child: BottomFade()),
        Padding(
          padding: EdgeInsets.fromLTRB(
            10,
            _kMargin,
            10,
            _kMargin + bottomInset,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _kMaxWidth),
            child: GlassSurface(
              height: kFloatingNavBarHeight,
              child: Padding(
                padding: const EdgeInsets.all(_kInset),
                child: _draggable(
                  Stack(
                    children: [
                      Positioned.fill(
                        child: _Indicator(
                          dragging: _drag != null,
                          index: _drag ?? selectedIndex.toDouble(),
                          count: items.length,
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < items.length; i++)
                            Expanded(
                              child: _NavButton(
                                item: items[i],
                                selected:
                                    i == (_drag?.round() ?? selectedIndex),
                                onTap: () => _select(i),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({
    required this.index,
    required this.count,
    required this.dragging,
  });

  final double index;
  final bool dragging;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedAlign(
      duration: dragging
          ? const Duration(milliseconds: 60)
          : AppPlatform.isCupertino
          ? const Duration(milliseconds: 420)
          : _kDuration,
      curve: AppPlatform.isCupertino && !dragging
          ? Curves.easeOutBack
          : Curves.easeOutCubic,
      alignment: AlignmentDirectional(-1 + 2 * index / (count - 1), 0),
      child: FractionallySizedBox(
        widthFactor: 1 / count,
        heightFactor: 1,
        child: AnimatedContainer(
          duration: _kDuration,
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: AppPlatform.isCupertino
                ? scheme.onSurface.withValues(alpha: dark ? 0.14 : 0.07)
                : scheme.primary.withValues(alpha: dark ? 0.20 : 0.10),
            borderRadius: AppPlatform.isCupertino
                ? BorderRadius.circular(kFloatingNavBarHeight / 2 - _kInset)
                : BorderRadiusDirectional.horizontal(
                    start: Radius.circular(
                      index == 0 ? kFloatingNavBarHeight / 2 - _kInset : 20,
                    ),
                    end: Radius.circular(
                      index == count - 1
                          ? kFloatingNavBarHeight / 2 - _kInset
                          : 20,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final FloatingNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Badge(
                isLabelVisible: item.badgeCount > 0,
                label: Text(
                  item.badgeCount > 99 ? '99+' : '${item.badgeCount}',
                ),
                backgroundColor: scheme.error,
                textColor: scheme.onError,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: AppIcon(
                    selected ? item.selectedIcon : item.icon,
                    key: ValueKey(selected),
                    size: 22,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10.5,
                      height: 1.2,
                      letterSpacing: -0.1,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
