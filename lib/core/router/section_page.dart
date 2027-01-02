import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../platform/app_platform.dart';
import '../shell/keyboard_space.dart';
import '../shell/shell_header_inset.dart';

MaterialPage<void> sectionPage(
  GoRouterState state,
  Widget child, {
  bool fullScreen = false,
  bool keyboardSpace = true,
}) {
  final content = keyboardSpace ? KeyboardSpace(child: child) : child;
  return MaterialPage<void>(
    key: state.pageKey,
    name: state.name ?? state.path,
    child: fullScreen
        ? Builder(
            builder: (context) => ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: FullScreenSurface(child: content),
            ),
          )
        : PageSurface(child: content),
  );
}

class PageSurface extends StatelessWidget {
  const PageSurface({super.key, required this.child, this.underHeader = false});

  final Widget child;
  final bool underHeader;

  @override
  Widget build(BuildContext context) {
    final header = ShellHeaderInset.maybeOf(context);
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: header == null || (underHeader && AppPlatform.isCupertino)
          ? child
          : Padding(
              padding: EdgeInsets.only(top: header.height),
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: SafeArea(top: false, bottom: false, child: child),
              ),
            ),
    );
  }
}

class FullScreenSurface extends StatelessWidget {
  const FullScreenSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final header = ShellHeaderInset.maybeOf(context);
    if (header == null) return child;
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(top: header.statusBar),
        viewPadding: media.viewPadding.copyWith(top: header.statusBar),
      ),
      child: child,
    );
  }
}

class HomeTransitionPage extends Page<void> {
  const HomeTransitionPage({super.key, super.name, required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _HomeRoute(this);
}

class _HomeRoute extends PageRoute<void>
    with MaterialRouteTransitionMixin<void> {
  _HomeRoute(HomeTransitionPage page) : super(settings: page);

  static final Animatable<Offset> _enterFromLeft = Tween<Offset>(
    begin: const Offset(-0.25, 0),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));
  static final Animatable<double> _fadeIn = CurveTween(curve: Curves.easeOut);

  @override
  bool get maintainState => true;

  @override
  Widget buildContent(BuildContext context) => PageSurface(
    underHeader: true,
    child: KeyboardSpace(child: (settings as HomeTransitionPage).child),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return super.buildTransitions(
      context,
      kAlwaysCompleteAnimation,
      secondaryAnimation,
      FadeTransition(
        opacity: animation.drive(_fadeIn),
        child: SlideTransition(
          position: animation.drive(_enterFromLeft),
          child: child,
        ),
      ),
    );
  }
}
