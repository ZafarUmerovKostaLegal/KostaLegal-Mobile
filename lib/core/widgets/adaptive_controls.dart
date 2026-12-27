import 'package:flutter/cupertino.dart'
    show CupertinoActivityIndicator, CupertinoSlidingSegmentedControl;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../platform/app_platform.dart';
import 'liquid_glass.dart';
import 'press_scale.dart';

class AppSpinner extends StatelessWidget {
  const AppSpinner({super.key, this.strokeWidth, this.color});

  final double? strokeWidth;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isCupertino) {
      return CircularProgressIndicator(strokeWidth: strokeWidth, color: color);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: CupertinoActivityIndicator(
        radius: strokeWidth == null ? 14 : 10,
        color: color,
      ),
    );
  }
}

class AppSegmentedControl<T extends Object> extends StatelessWidget {
  const AppSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelectionChanged,
    this.showSelectedIcon = true,
    this.style,
  });

  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;
  final bool showSelectedIcon;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) {
    final onChanged = onSelectionChanged;
    if (!AppPlatform.isCupertino) {
      return SegmentedButton<T>(
        segments: segments,
        selected: selected,
        onSelectionChanged: onChanged,
        showSelectedIcon: showSelectedIcon,
        style: style,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return IgnorePointer(
      ignoring: onChanged == null,
      child: Opacity(
        opacity: onChanged == null ? 0.5 : 1,
        child: CupertinoSlidingSegmentedControl<T>(
          groupValue: selected.firstOrNull,
          disabledChildren: {
            for (final segment in segments)
              if (!segment.enabled) segment.value,
          },
          onValueChanged: (value) {
            if (value == null) return;
            HapticFeedback.selectionClick();
            onChanged?.call({value});
          },
          children: {
            for (final segment in segments)
              segment.value: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      fontSize: 14,
                      letterSpacing: -0.2,
                      color: scheme.onSurface,
                      fontWeight: selected.contains(segment.value)
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 5,
                      children: [?segment.icon, ?segment.label],
                    ),
                  ),
                ),
              ),
          },
        ),
      ),
    );
  }
}

const Object _defaultHeroTag = 'app-fab';

enum _FabSize { regular, small, extended }

class AppFab extends StatelessWidget {
  const AppFab({
    super.key,
    required this.onPressed,
    required Widget this.child,
    this.tooltip,
    this.heroTag = _defaultHeroTag,
    this.elevation,
    this.highlightElevation,
    this.backgroundColor,
    this.foregroundColor,
  }) : _size = _FabSize.regular,
       icon = null,
       label = null;

  const AppFab.small({
    super.key,
    required this.onPressed,
    required Widget this.child,
    this.tooltip,
    this.heroTag = _defaultHeroTag,
    this.elevation,
    this.highlightElevation,
    this.backgroundColor,
    this.foregroundColor,
  }) : _size = _FabSize.small,
       icon = null,
       label = null;

  const AppFab.extended({
    super.key,
    required this.onPressed,
    required Widget this.label,
    this.icon,
    this.tooltip,
    this.heroTag = _defaultHeroTag,
    this.elevation,
    this.highlightElevation,
    this.backgroundColor,
    this.foregroundColor,
  }) : _size = _FabSize.extended,
       child = null;

  final VoidCallback? onPressed;
  final Widget? child;
  final Widget? icon;
  final Widget? label;
  final String? tooltip;
  final Object? heroTag;
  final double? elevation;
  final double? highlightElevation;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final _FabSize _size;

  Widget _material() => switch (_size) {
    _FabSize.regular => FloatingActionButton(
      heroTag: heroTag,
      onPressed: onPressed,
      tooltip: tooltip,
      elevation: elevation,
      highlightElevation: highlightElevation,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      child: child,
    ),
    _FabSize.small => FloatingActionButton.small(
      heroTag: heroTag,
      onPressed: onPressed,
      tooltip: tooltip,
      elevation: elevation,
      highlightElevation: highlightElevation,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      child: child,
    ),
    _FabSize.extended => FloatingActionButton.extended(
      heroTag: heroTag,
      onPressed: onPressed,
      tooltip: tooltip,
      elevation: elevation,
      highlightElevation: highlightElevation,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      icon: icon,
      label: label!,
    ),
  };

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isCupertino) return _material();
    final scheme = Theme.of(context).colorScheme;
    final ink = foregroundColor ?? scheme.onPrimary;
    final extended = _size == _FabSize.extended;
    final height = switch (_size) {
      _FabSize.regular => 56.0,
      _FabSize.small => 44.0,
      _FabSize.extended => 52.0,
    };
    final button = PressScale(
      enabled: onPressed != null,
      scale: 1.06,
      child: LiquidGlass(
        color: backgroundColor ?? scheme.primary,
        height: height,
        width: extended ? null : height,
        child: InkWell(
          onTap: onPressed,
          child: IconTheme.merge(
            data: IconThemeData(color: ink, size: 24),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
                color: ink,
              ),
              child: extended
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 8,
                        children: [?icon, label!],
                      ),
                    )
                  : Center(child: child),
            ),
          ),
        ),
      ),
    );
    final semantic = Semantics(
      button: true,
      enabled: onPressed != null,
      child: button,
    );
    return tooltip == null
        ? semantic
        : Tooltip(message: tooltip!, child: semantic);
  }
}
