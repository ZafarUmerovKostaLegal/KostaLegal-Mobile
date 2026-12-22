import 'package:flutter/material.dart';

class ShellModalObserver extends NavigatorObserver with ChangeNotifier {
  final _routes = <ModalRoute<dynamic>>[];
  final _closing = <ModalRoute<dynamic>, AnimationStatusListener>{};

  List<ModalRoute<dynamic>> get dimming => List.unmodifiable(_routes);

  ModalRoute<dynamic>? get top {
    for (final route in _routes.reversed) {
      if (!_closing.containsKey(route)) return route;
    }
    return null;
  }

  static bool _dims(Route<dynamic>? route) =>
      route is PopupRoute &&
      route.barrierColor != null &&
      route.barrierColor!.a > 0;

  void _add(Route<dynamic>? route) {
    if (_dims(route)) {
      _routes.add(route! as ModalRoute<dynamic>);
      notifyListeners();
    }
  }

  void _close(Route<dynamic> route) {
    if (route is! ModalRoute || !_routes.contains(route)) return;
    final animation = route.animation;
    if (animation == null || animation.isDismissed) {
      _remove(route);
      return;
    }
    void listener(AnimationStatus status) {
      if (status.isDismissed) _remove(route);
    }

    _closing[route] = listener;
    animation.addStatusListener(listener);
    notifyListeners();
  }

  void _remove(Route<dynamic>? route) {
    if (route is! ModalRoute || !_routes.remove(route)) return;
    final listener = _closing.remove(route);
    if (listener != null) route.animation?.removeStatusListener(listener);
    notifyListeners();
  }

  @override
  void dispose() {
    for (final MapEntry(:key, :value) in _closing.entries) {
      key.animation?.removeStatusListener(value);
    }
    _closing.clear();
    _routes.clear();
    super.dispose();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _close(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _remove(oldRoute);
    _add(newRoute);
  }
}

class ShellModalScrim extends StatelessWidget {
  const ShellModalScrim({
    super.key,
    required this.observer,
    required this.child,
  });

  final ShellModalObserver observer;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      child,
      Positioned.fill(
        child: ListenableBuilder(
          listenable: observer,
          builder: (context, _) {
            final top = observer.top;
            return IgnorePointer(
              ignoring: top == null,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: top != null && top.barrierDismissible
                    ? () => top.navigator?.maybePop()
                    : null,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    for (final route in observer.dimming)
                      if (route.animation case final animation?)
                        _Barrier(
                          key: ObjectKey(route),
                          route: route,
                          animation: animation,
                        ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}

class _Barrier extends AnimatedWidget {
  const _Barrier({
    super.key,
    required this.route,
    required Animation<double> animation,
  }) : super(listenable: animation);

  final ModalRoute<dynamic> route;

  @override
  Widget build(BuildContext context) {
    final color = route.barrierColor!;
    final shade = ColorTween(
      begin: color.withValues(alpha: 0),
      end: color,
    ).chain(CurveTween(curve: route.barrierCurve));
    return ColoredBox(color: shade.evaluate(listenable as Animation<double>)!);
  }
}
