import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_controls.dart';
import 'glass_surface.dart';

const double _kInset = 6;
const double _kMargin = 8;
const double _kMinHeight = 56;
const double _kMaxWidth = 560;
const double _kRadius = 18;

class AppToolbarRow extends StatelessWidget {
  const AppToolbarRow({
    super.key,
    required this.search,
    this.actions = const [],
  });

  final Widget search;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Expanded(child: search),
        for (final action in actions) ...[const SizedBox(width: 4), action],
      ],
    );
    return GlassControls.of(context) ? row : AppSearchSurface(child: row);
  }
}

class AppToolbarScaffold extends StatelessWidget {
  const AppToolbarScaffold({
    super.key,
    required this.toolbar,
    required this.body,
    this.appBar,
    this.floatingActionButton,
    this.backgroundColor,
  });

  final AppToolbarRow toolbar;
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    extendBody: true,
    backgroundColor: backgroundColor,
    appBar: appBar,
    floatingActionButton: floatingActionButton,
    body: body,
    bottomNavigationBar: AppBottomToolbar(child: toolbar),
  );
}

class AppBottomToolbar extends StatelessWidget {
  const AppBottomToolbar({super.key, required this.child, this.fade = true});

  final Widget child;
  final bool fade;

  @override
  Widget build(BuildContext context) {
    final bottom = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewInsetsOf(context).bottom,
    );
    final text = MediaQuery.textScalerOf(context).scale(16) * 1.35;
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        if (fade) const Positioned.fill(child: BottomFade()),
        Padding(
          padding: EdgeInsets.fromLTRB(12, _kMargin, 12, _kMargin + bottom),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _kMaxWidth),
            child: TextFieldTapRegion(
              child: GlassSurface(
                height: math.max(_kMinHeight, text + 22 + _kInset * 2),
                radius: _kRadius,
                child: Padding(
                  padding: const EdgeInsets.all(_kInset),
                  child: GlassControls(child: child),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
