import 'package:flutter/material.dart';

class CollapsibleHeader extends StatefulWidget {
  const CollapsibleHeader({
    super.key,
    required this.visible,
    required this.builder,
  });

  final bool visible;
  final WidgetBuilder builder;

  @override
  State<CollapsibleHeader> createState() => _CollapsibleHeaderState();
}

class _CollapsibleHeaderState extends State<CollapsibleHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 260),
    value: widget.visible ? 1 : 0,
  );
  late final CurvedAnimation _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  late final Animation<Offset> _offset = Tween<Offset>(
    begin: const Offset(0, -1),
    end: Offset.zero,
  ).animate(_curve);

  Widget? _lastVisible;

  @override
  void didUpdateWidget(CollapsibleHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible != oldWidget.visible) {
      widget.visible ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.visible) _lastVisible = widget.builder(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final header = _lastVisible;
        if (header == null || _controller.isDismissed) {
          return const SizedBox.shrink();
        }
        return IgnorePointer(
          ignoring: !widget.visible,
          child: SlideTransition(position: _offset, child: header),
        );
      },
    );
  }
}
