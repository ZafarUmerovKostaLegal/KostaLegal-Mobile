import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;

abstract final class ResponsiveLayout {
  static const double compactBreakpoint = 600;
  static const double tabletBreakpoint = 900;
  static const double contentMaxWidth = 960;

  static bool isCompact(double width) => width < compactBreakpoint;

  static bool isTabletOrWider(double width) => width >= tabletBreakpoint;

  static double horizontalPadding(double width) {
    if (width >= tabletBreakpoint) return 24;
    if (width >= compactBreakpoint) return 20;
    return 16;
  }

  static int gridColumns(double width, {int maxColumns = 4}) {
    if (width >= tabletBreakpoint) return maxColumns;
    if (width >= 520) return 2;
    return 1;
  }

  static double gridAspectRatio(double width, int columns) {
    if (columns >= 4) return 2.1;
    if (columns == 2) {
      if (width < 380) return 2.35;
      return 2.55;
    }
    return 3.2;
  }
}

class PageInsets extends InheritedWidget {
  const PageInsets({super.key, required this.gutter, required super.child});

  final double gutter;

  static double gutterOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PageInsets>();
    if (scope != null) return scope.gutter;
    return ResponsiveLayout.horizontalPadding(MediaQuery.sizeOf(context).width);
  }

  static double bottomOf(BuildContext context, {bool fab = false}) =>
      math.max(
        MediaQuery.viewPaddingOf(context).bottom,
        MediaQuery.paddingOf(context).bottom,
      ) +
      (fab ? 88 : 16);

  static EdgeInsets horizontal(BuildContext context) =>
      EdgeInsets.symmetric(horizontal: gutterOf(context));

  static EdgeInsets list(
    BuildContext context, {
    double top = 0,
    bool fab = false,
  }) {
    final g = gutterOf(context);
    return EdgeInsets.fromLTRB(g, top, g, bottomOf(context, fab: fab));
  }

  @override
  bool updateShouldNotify(PageInsets oldWidget) => oldWidget.gutter != gutter;
}

class PageGutter extends StatelessWidget {
  const PageGutter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: PageInsets.horizontal(context), child: child);
}

class ResponsivePageBody extends StatelessWidget {
  const ResponsivePageBody({
    super.key,
    required this.child,
    this.maxWidth = ResponsiveLayout.contentMaxWidth,
    this.edgeToEdge = false,
    this.top = 12,
  });

  final Widget child;
  final double maxWidth;
  final bool edgeToEdge;
  final double top;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final base = ResponsiveLayout.horizontalPadding(width);
        final centered = width > maxWidth + base * 2
            ? (width - maxWidth) / 2
            : base;
        if (edgeToEdge) {
          return PageInsets(
            gutter: centered,
            child: Padding(
              padding: EdgeInsets.only(top: top),
              child: child,
            ),
          );
        }
        return PageInsets(
          gutter: 0,
          child: Padding(
            padding: EdgeInsets.fromLTRB(centered, top, centered, 0),
            child: child,
          ),
        );
      },
    );
  }
}

class EdgeBleed extends StatelessWidget {
  const EdgeBleed({super.key, required this.extent, required this.child});

  final double extent;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth + extent * 2;
      return OverflowBox(
        fit: OverflowBoxFit.deferToChild,
        minWidth: width,
        maxWidth: width,
        child: child,
      );
    },
  );
}

class PageBleed extends StatelessWidget {
  const PageBleed({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

List<Widget> withPageGutter(List<Widget> children) => [
  for (final c in children)
    if (c is PageBleed || (c is SizedBox && c.child == null))
      c
    else
      PageGutter(child: c),
];
