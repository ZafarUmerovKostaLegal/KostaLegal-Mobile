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
  });

  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = onSelectionChanged;
    if (!AppPlatform.isCupertino) {
      return _SegmentTrack<T>(
        segments: segments,
        selected: selected,
        onChanged: onChanged,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return IgnorePointer(
      ignoring: onChanged == null,
      child: Opacity(
        opacity: onChanged == null ? 0.5 : 1,
        child: SizedBox(
          width: double.infinity,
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
                  padding: const EdgeInsets.symmetric(
                    vertical: 7,
                    horizontal: 4,
                  ),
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
      ),
    );
  }
}

class _SegmentTrack<T extends Object> extends StatelessWidget {
  const _SegmentTrack({
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final index = segments.indexWhere((s) => selected.contains(s.value));
    final last = segments.length - 1;
    return Opacity(
      opacity: onChanged == null ? 0.5 : 1,
      child: Container(
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: scheme.onSurface.withValues(alpha: dark ? 0.1 : 0.06),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (index >= 0)
              AnimatedAlign(
                duration: duration,
                curve: Curves.easeOutCubic,
                alignment: AlignmentDirectional(
                  last == 0 ? 0 : index * 2 / last - 1,
                  0,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / segments.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: dark
                          ? Color.alphaBlend(
                              scheme.onSurface.withValues(alpha: 0.14),
                              scheme.surface,
                            )
                          : scheme.surface,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Row(
              children: [
                for (final (i, segment) in segments.indexed)
                  Expanded(child: _item(scheme, segment, i == index, duration)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _item(
    ColorScheme scheme,
    ButtonSegment<T> segment,
    bool active,
    Duration duration,
  ) {
    final enabled = segment.enabled && onChanged != null;
    final ink = active
        ? scheme.primary
        : scheme.onSurfaceVariant.withValues(alpha: segment.enabled ? 1 : 0.4);
    final item = Semantics(
      button: true,
      selected: active,
      enabled: enabled,
      inMutuallyExclusiveGroup: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: enabled
              ? () {
                  if (!active) onChanged!({segment.value});
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: IconTheme.merge(
                  data: IconThemeData(size: 18, color: ink),
                  child: Builder(
                    builder: (context) => AnimatedDefaultTextStyle(
                      duration: duration,
                      style: DefaultTextStyle.of(context).style.copyWith(
                        fontSize: 13.5,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [?segment.icon, ?segment.label],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final tooltip = segment.tooltip;
    return tooltip == null ? item : Tooltip(message: tooltip, child: item);
  }
}

const Object _defaultHeroTag = 'app-fab';

class AppFab extends StatelessWidget {
  const AppFab({
    super.key,
    required this.onPressed,
    required this.child,
    this.tooltip,
    this.heroTag = _defaultHeroTag,
    this.backgroundColor,
    this.foregroundColor,
  }) : _dimension = 48,
       _radius = 14;

  const AppFab.small({
    super.key,
    required this.onPressed,
    required this.child,
    this.tooltip,
    this.heroTag = _defaultHeroTag,
    this.backgroundColor,
    this.foregroundColor,
  }) : _dimension = 40,
       _radius = 12;

  final VoidCallback? onPressed;
  final Widget child;
  final String? tooltip;
  final Object? heroTag;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double _dimension;
  final double _radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = foregroundColor ?? scheme.onPrimary;
    final fill =
        backgroundColor ??
        scheme.primary.withValues(alpha: onPressed == null ? 0.4 : 1);
    if (!AppPlatform.isCupertino) {
      return SizedBox.square(
        dimension: _dimension,
        child: FloatingActionButton(
          heroTag: heroTag,
          onPressed: onPressed,
          tooltip: tooltip,
          elevation: onPressed == null ? 0 : 2,
          highlightElevation: 4,
          backgroundColor: fill,
          foregroundColor: ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_radius),
          ),
          child: child,
        ),
      );
    }
    final semantic = Semantics(
      button: true,
      enabled: onPressed != null,
      child: PressScale(
        enabled: onPressed != null,
        scale: 1.06,
        child: LiquidGlass(
          color: fill,
          radius: _radius,
          height: _dimension,
          width: _dimension,
          child: InkWell(
            onTap: onPressed,
            child: IconTheme.merge(
              data: IconThemeData(color: ink, size: 24),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
    return tooltip == null
        ? semantic
        : Tooltip(message: tooltip!, child: semantic);
  }
}
