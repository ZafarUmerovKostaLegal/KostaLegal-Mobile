import 'dart:math';

import 'package:flutter/material.dart';

double festiveNoise(num i, num s) {
  final v = sin(i * 12.9898 + s * 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

class Garland extends StatefulWidget {
  const Garland({super.key});

  static const height = 56.0;

  @override
  State<Garland> createState() => _GarlandState();
}

class _GarlandState extends State<Garland> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 26),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(double.infinity, Garland.height),
          painter: _GarlandPainter(
            _clock,
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      ),
    ),
  );
}

class _GarlandPainter extends CustomPainter {
  _GarlandPainter(this.clock, {required this.dark}) : super(repaint: clock);

  final Animation<double> clock;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final parts = max(2, (size.width / 190).round());
    final width = size.width / parts;
    _strand(canvas, size, width, offset: -width / 2, sag: 30, back: true);
    _strand(canvas, size, width, offset: 0, sag: 20, back: false);
  }

  void _strand(
    Canvas canvas,
    Size size,
    double width, {
    required double offset,
    required double sag,
    required bool back,
  }) {
    final wire = Path();
    var part = 0;
    for (var x = offset; x < size.width; x += width, part++) {
      final depth = sag + (part.isOdd ? 5 : 0) + festiveNoise(part, 3) * 4;
      wire
        ..moveTo(x, -2)
        ..quadraticBezierTo(x + width / 2, -2 + 2 * depth, x + width, -2);
    }
    canvas.drawPath(
      wire,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = back ? 0.8 : 1.1
        ..color = (dark ? const Color(0xFFB9C4D4) : const Color(0xFF3F5A48))
            .withValues(alpha: back ? 0.3 : 0.6),
    );
    var i = 0;
    for (final metric in wire.computeMetrics()) {
      for (var at = 11.0; at < metric.length; at += 22, i++) {
        final point = metric.getTangentForOffset(at)!.position;
        final wave =
            0.5 +
            0.5 *
                sin(
                  2 *
                      pi *
                      (clock.value * (5 + (i % 4)) +
                          point.dx / size.width +
                          festiveNoise(i, 13) * 0.4),
                );
        final glow = back ? 0.35 : 0.45 + 0.55 * wave;
        final gold = !back && festiveNoise(i, 11) < 0.3;
        final color = gold ? const Color(0xFFFFB83D) : const Color(0xFFFFE3A0);
        canvas
          ..drawCircle(
            point,
            back ? 3 : 5.5,
            Paint()..color = color.withValues(alpha: 0.28 * glow),
          )
          ..drawCircle(
            point,
            back ? 1.3 : 2.2,
            Paint()
              ..color = Color.lerp(
                const Color(0xFFE0A030),
                color,
                glow,
              )!.withValues(alpha: back ? 0.6 : 1),
          );
      }
    }
  }

  @override
  bool shouldRepaint(_GarlandPainter old) => old.dark != dark;
}
