import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 300);

  static const Curve enter = Curves.easeOutCubic;

  static const Curve exit = Curves.easeInCubic;

  static const Curve emphasized = Cubic(0.2, 0.0, 0.0, 1.0);
}

final Animatable<double> _fade = CurveTween(curve: Curves.easeOut);
final Animatable<Offset> _slideIn = Tween<Offset>(
  begin: const Offset(1, 0),
  end: Offset.zero,
).chain(CurveTween(curve: Motion.emphasized));
final Animatable<Offset> _slideUnder = Tween<Offset>(
  begin: Offset.zero,
  end: const Offset(-0.25, 0),
).chain(CurveTween(curve: Motion.emphasized));

CustomTransitionPage<void> fadePage({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: Motion.fast,
    reverseTransitionDuration: Motion.fast,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return SlideTransition(
        position: secondaryAnimation.drive(_slideUnder),
        child: FadeTransition(opacity: animation.drive(_fade), child: child),
      );
    },
  );
}

CustomTransitionPage<void> slidePage({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: Motion.slow,
    reverseTransitionDuration: Motion.medium,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return SlideTransition(
        position: secondaryAnimation.drive(_slideUnder),
        child: SlideTransition(
          position: animation.drive(_slideIn),
          child: child,
        ),
      );
    },
  );
}

class Appear extends StatefulWidget {
  const Appear({super.key, required this.child, this.animate = true});

  final Widget child;

  final bool animate;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Motion.medium,
    value: widget.animate ? 0 : 1,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Motion.enter,
  );
  late final Animation<Offset> _offset = Tween<Offset>(
    begin: const Offset(0, 0.25),
    end: Offset.zero,
  ).animate(_curve);

  @override
  void initState() {
    super.initState();
    if (widget.animate) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        if (_controller.isCompleted) return child!;
        return SizeTransition(
          sizeFactor: _curve,
          axisAlignment: -1,
          child: FadeTransition(
            opacity: _curve,
            child: SlideTransition(position: _offset, child: child),
          ),
        );
      },
    );
  }
}
