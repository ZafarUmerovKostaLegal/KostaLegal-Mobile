import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/liquid_glass.dart';
import '../../../../core/platform/app_platform.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/router/app_routes.dart';
import '../../domain/timesheet_dates.dart';
import '../tt_global_timer_controller.dart';
import '../tt_timer_overlay_prefs.dart';

class TtGlobalTimerOverlay extends StatefulWidget {
  const TtGlobalTimerOverlay({super.key});

  @override
  State<TtGlobalTimerOverlay> createState() => _TtGlobalTimerOverlayState();
}

class _TtGlobalTimerOverlayState extends State<TtGlobalTimerOverlay> {
  static const _expandedMaxWidth = 360.0;
  static const _collapsedWidth = 156.0;
  static const _barHeight = 56.0;
  static const _actionSize = 34.0;

  double _normX = 0.5;
  double _normY = 0;
  bool _collapsed = false;
  bool _prefsLoaded = false;
  bool _dragging = false;
  Offset? _dragStartLocal;
  Offset? _originAtDragStart;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefsLoaded) return;
    final prefs = context.read<TtTimerOverlayPrefs>();
    _normX = prefs.dx;
    _normY = prefs.dy;
    _collapsed = prefs.collapsed;
    _prefsLoaded = true;
  }

  double _barWidth(double usableWidth) {
    if (_collapsed) {
      return _collapsedWidth.clamp(0.0, usableWidth);
    }
    return usableWidth.clamp(0.0, _expandedMaxWidth);
  }

  Size _widgetSize(double usableWidth) =>
      Size(_barWidth(usableWidth), _barHeight);

  Offset _clampOrigin(Size area, Offset origin, Size size) {
    final maxX = (area.width - size.width).clamp(0.0, double.infinity);
    final maxY = (area.height - size.height).clamp(0.0, double.infinity);
    return Offset(origin.dx.clamp(0.0, maxX), origin.dy.clamp(0.0, maxY));
  }

  Offset _originFromNorm(Size area, Size size) {
    final maxX = (area.width - size.width).clamp(0.0, double.infinity);
    final maxY = (area.height - size.height).clamp(0.0, double.infinity);
    return Offset(maxX * _normX, maxY * _normY);
  }

  void _persist(Size area, Offset origin, Size size) {
    final maxX = (area.width - size.width).clamp(0.0, double.infinity);
    final maxY = (area.height - size.height).clamp(0.0, double.infinity);
    _normX = maxX == 0 ? 0 : (origin.dx / maxX).clamp(0.0, 1.0);
    _normY = maxY == 0 ? 0 : (origin.dy / maxY).clamp(0.0, 1.0);
    context.read<TtTimerOverlayPrefs>().save(
      dx: _normX,
      dy: _normY,
      collapsed: _collapsed,
    );
  }

  void _toggleCollapsed(Size area, Offset currentOrigin) {
    setState(() => _collapsed = !_collapsed);
    final size = _widgetSize(area.width);
    final next = _clampOrigin(area, currentOrigin, size);
    _persist(area, next, size);
  }

  @override
  Widget build(BuildContext context) {
    return Selector<
      TtGlobalTimerController,
      ({bool active, bool paused, bool busy, String title, String subtitle})
    >(
      selector: (_, timer) {
        final data = timer.timer;
        return (
          active: timer.isActive,
          paused: timer.isPaused,
          busy: timer.busy,
          title: data?.titleLine ?? '',
          subtitle: data?.subtitleLine ?? '',
        );
      },
      builder: (context, view, _) {
        if (!view.active) return const SizedBox.shrink();

        final timer = context.read<TtGlobalTimerController>();
        final mq = MediaQuery.of(context);
        final padding = mq.padding;
        final usable = Size(
          (mq.size.width - padding.left - padding.right).clamp(0.0, 10000),
          (mq.size.height - padding.top - padding.bottom).clamp(0.0, 10000),
        );
        if (usable.width < 160 || usable.height < 160) {
          return const SizedBox.shrink();
        }
        final size = _widgetSize(usable.width);
        var origin = _originFromNorm(usable, size);
        origin = _clampOrigin(usable, origin, size);

        return Positioned(
          left: padding.left + origin.dx,
          top: padding.top + origin.dy,
          width: size.width,
          height: size.height,
          child: GestureDetector(
            onPanStart: (details) {
              _dragging = true;
              _dragStartLocal = details.globalPosition;
              _originAtDragStart = origin;
            },
            onPanUpdate: (details) {
              if (!_dragging ||
                  _dragStartLocal == null ||
                  _originAtDragStart == null) {
                return;
              }
              final delta = details.globalPosition - _dragStartLocal!;
              final next = _clampOrigin(
                usable,
                _originAtDragStart! + delta,
                size,
              );
              setState(() {
                final maxX = (usable.width - size.width).clamp(
                  0.0,
                  double.infinity,
                );
                final maxY = (usable.height - size.height).clamp(
                  0.0,
                  double.infinity,
                );
                _normX = maxX == 0 ? 0 : next.dx / maxX;
                _normY = maxY == 0 ? 0 : next.dy / maxY;
              });
            },
            onPanEnd: (_) {
              _dragging = false;
              _dragStartLocal = null;
              _originAtDragStart = null;
              final currentSize = _widgetSize(usable.width);
              _persist(
                usable,
                _originFromNorm(usable, currentSize),
                currentSize,
              );
            },
            child: Material(
              color: Colors.transparent,
              elevation: 0,
              child: _TimerSurface(
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1D24),
                  borderRadius: BorderRadius.circular(_collapsed ? 16 : 18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(_collapsed ? 16 : 18),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      10,
                      _collapsed ? 8 : 8,
                      6,
                      _collapsed ? 8 : 8,
                    ),
                    child: _collapsed
                        ? _CollapsedBody(
                            paused: view.paused,
                            onExpand: () => _toggleCollapsed(usable, origin),
                          )
                        : _ExpandedBody(
                            title: view.title,
                            subtitle: view.subtitle,
                            paused: view.paused,
                            busy: view.busy,
                            onCollapse: () => _toggleCollapsed(usable, origin),
                            onOpenTimesheet: () =>
                                context.go(AppRoutes.timeTracking),
                            onTogglePause: () =>
                                view.paused ? timer.resume() : timer.pause(),
                            onStop: () => timer.stop(),
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TimerSurface extends StatelessWidget {
  const _TimerSurface({required this.decoration, required this.child});

  final BoxDecoration decoration;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppPlatform.isCupertino
      ? LiquidGlass(
          radius: 28,
          color: const Color(0xFF1C1C1E).withValues(alpha: 0.86),
          child: child,
        )
      : DecoratedBox(decoration: decoration, child: child);
}

class _ElapsedText extends StatelessWidget {
  const _ElapsedText({required this.style});

  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Selector<TtGlobalTimerController, int>(
      selector: (_, timer) => timer.elapsedSeconds,
      builder: (context, seconds, _) {
        return Text(
          TimesheetDates.formatHms(seconds),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          style: style,
        );
      },
    );
  }
}

class _CollapsedBody extends StatelessWidget {
  const _CollapsedBody({required this.paused, required this.onExpand});

  final bool paused;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _PulseDot(paused: paused),
        const SizedBox(width: 8),
        const Expanded(
          child: _ElapsedText(
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
              letterSpacing: 0.2,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(width: 4),
        _SquareAction(
          icon: Icons.open_in_full_rounded,
          background: const Color(0xFF2A2F3A),
          foreground: Colors.white70,
          onPressed: onExpand,
          size: 32,
        ),
      ],
    );
  }
}

class _ExpandedBody extends StatelessWidget {
  const _ExpandedBody({
    required this.title,
    required this.subtitle,
    required this.paused,
    required this.busy,
    required this.onCollapse,
    required this.onOpenTimesheet,
    required this.onTogglePause,
    required this.onStop,
  });

  final String title;
  final String subtitle;
  final bool paused;
  final bool busy;
  final VoidCallback onCollapse;
  final VoidCallback onOpenTimesheet;
  final VoidCallback onTogglePause;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    const elapsedStyle = TextStyle(
      color: Colors.white,
      fontWeight: FontWeight.w700,
      fontSize: 17,
      letterSpacing: 0.2,
      fontFeatures: [FontFeature.tabularFigures()],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final showMeta = constraints.maxWidth >= 300;
        final showOpen = constraints.maxWidth >= 260;

        final actions = <Widget>[
          _PulseDot(paused: paused),
          const SizedBox(width: 8),
          const _ElapsedText(style: elapsedStyle),
          if (showMeta) ...[
            const SizedBox(width: 10),
            SizedBox(
              width: (constraints.maxWidth - 220).clamp(48.0, 140.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      height: 1.15,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontWeight: FontWeight.w500,
                        fontSize: 11,
                        height: 1.1,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(width: 4),
          _SquareAction(
            icon: Icons.keyboard_arrow_down_rounded,
            background: const Color(0xFF2A2F3A),
            foreground: Colors.white70,
            onPressed: onCollapse,
            size: _TtGlobalTimerOverlayState._actionSize,
          ),
          if (showOpen) ...[
            const SizedBox(width: 4),
            _SquareAction(
              icon: Icons.work_outline_rounded,
              background: const Color(0xFF2A2F3A),
              foreground: Colors.white70,
              onPressed: onOpenTimesheet,
              size: _TtGlobalTimerOverlayState._actionSize,
            ),
          ],
          const SizedBox(width: 4),
          _SquareAction(
            icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            background: const Color(0xFFF59E0B),
            foreground: Colors.white,
            onPressed: busy ? null : onTogglePause,
            size: _TtGlobalTimerOverlayState._actionSize,
          ),
          const SizedBox(width: 4),
          _SquareAction(
            icon: Icons.stop_rounded,
            background: const Color(0xFFEF4444),
            foreground: Colors.white,
            onPressed: busy ? null : onStop,
            size: _TtGlobalTimerOverlayState._actionSize,
          ),
        ];

        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SizedBox(
            height: constraints.maxHeight,
            child: Row(mainAxisSize: MainAxisSize.min, children: actions),
          ),
        );
      },
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.paused});

  final bool paused;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _opacity = Tween(begin: 0.35, end: 1.0).animate(_controller);
    if (!widget.paused) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _PulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paused) {
      _controller.stop();
      _controller.value = 1;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: widget.paused ? const AlwaysStoppedAnimation(0.45) : _opacity,
      child: Container(
        width: 9,
        height: 9,
        decoration: const BoxDecoration(
          color: Color(0xFFEF4444),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _SquareAction extends StatelessWidget {
  const _SquareAction({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onPressed,
    this.size = 36,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: size,
          height: size,
          child: AppIcon(icon, size: size * 0.55, color: foreground),
        ),
      ),
    );
  }
}
