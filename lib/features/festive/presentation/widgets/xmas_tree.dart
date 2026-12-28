import 'dart:math';

import 'package:flutter/material.dart';

import 'garland.dart';

class XmasTree extends StatefulWidget {
  const XmasTree({super.key, required this.label, required this.onOpen});

  static const size = Size(82, 109);

  final String label;
  final VoidCallback onOpen;

  @override
  State<XmasTree> createState() => _XmasTreeState();
}

class _XmasTreeState extends State<XmasTree>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 13),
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
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onOpen,
      child: RepaintBoundary(
        child: CustomPaint(
          size: XmasTree.size,
          painter: _TreePainter(
            _clock,
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      ),
    ),
  );
}

typedef _Tier = ({double top, double base, double half, int tips});

const _cx = 70.0;
const List<_Tier> _tiers = [
  (top: 20, base: 50, half: 17, tips: 3),
  (top: 33, base: 72, half: 27, tips: 4),
  (top: 49, base: 97, half: 37, tips: 5),
  (top: 67, base: 123, half: 47, tips: 6),
  (top: 87, base: 150, half: 58, tips: 7),
];

const _balls = [
  (x: 62.0, y: 47.0, r: 3.0, tone: 0),
  (x: 80.0, y: 66.0, r: 3.4, tone: 1),
  (x: 56.0, y: 70.0, r: 3.2, tone: 2),
  (x: 70.0, y: 88.0, r: 3.8, tone: 0),
  (x: 94.0, y: 93.0, r: 3.4, tone: 3),
  (x: 43.0, y: 96.0, r: 3.6, tone: 1),
  (x: 60.0, y: 116.0, r: 4.0, tone: 3),
  (x: 85.0, y: 118.0, r: 4.2, tone: 0),
  (x: 31.0, y: 143.0, r: 4.0, tone: 0),
  (x: 55.0, y: 143.0, r: 4.2, tone: 1),
  (x: 78.0, y: 145.0, r: 4.0, tone: 2),
  (x: 104.0, y: 143.0, r: 4.2, tone: 1),
];

const _tones = [
  (Color(0xFFE2475A), Color(0xFF7A1424)),
  (Color(0xFFF6D27A), Color(0xFFA8701E)),
  (Color(0xFFEEF2F7), Color(0xFF8C99AA)),
  (Color(0xFFA9D4F5), Color(0xFF2F6C9E)),
];

List<Offset> _tips(_Tier tier) => [
  for (var k = 0; k <= tier.tips; k++)
    () {
      final x = _cx - tier.half + 2 * tier.half * k / tier.tips;
      final t = (x - _cx).abs() / tier.half;
      return Offset(x, tier.base + 3 * (1 - t * t) - (k % 2) * 1.2);
    }(),
];

Path _tierPath(_Tier tier) {
  final points = _tips(tier);
  final depth = (tier.base - tier.top) * 0.16;
  final first = points.first;
  final last = points.last;
  final path = Path()
    ..moveTo(_cx, tier.top)
    ..cubicTo(
      _cx - tier.half * 0.25,
      tier.top + 8,
      first.dx + 5,
      first.dy - 12,
      first.dx,
      first.dy,
    );
  for (var k = 0; k < points.length - 1; k++) {
    final a = points[k];
    final b = points[k + 1];
    final step = (b.dx - a.dx) * 0.18;
    path
      ..quadraticBezierTo(
        a.dx + step,
        a.dy - depth * 0.15,
        (a.dx + b.dx) / 2,
        min(a.dy, b.dy) - depth,
      )
      ..quadraticBezierTo(b.dx - step, b.dy - depth * 0.15, b.dx, b.dy);
  }
  return path
    ..cubicTo(
      last.dx - 5,
      last.dy - 12,
      _cx + tier.half * 0.25,
      tier.top + 8,
      _cx,
      tier.top,
    )
    ..close();
}

Path _star(Offset center, double outer, double inner) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final radius = i.isOdd ? inner : outer;
    final angle = -pi / 2 + i * pi / 5;
    final point = center + Offset(cos(angle), sin(angle)) * radius;
    i == 0 ? path.moveTo(point.dx, point.dy) : path.lineTo(point.dx, point.dy);
  }
  return path..close();
}

class _TreePainter extends CustomPainter {
  _TreePainter(this.clock, {required this.dark}) : super(repaint: clock);

  static final _paths = [for (final tier in _tiers) _tierPath(tier)];

  final Animation<double> clock;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 140, size.height / 186)
      ..drawOval(
        const Rect.fromLTWH(14, 164, 112, 16),
        Paint()..color = Colors.black.withValues(alpha: dark ? 0.35 : 0.1),
      )
      ..drawRRect(
        RRect.fromLTRBR(63, 146, 77, 172, const Radius.circular(2)),
        Paint()..color = const Color(0xFF6B4528),
      )
      ..drawOval(
        const Rect.fromLTWH(28, 164, 84, 13),
        Paint()..color = dark ? const Color(0xFFDCE6F2) : Colors.white,
      )
      ..drawOval(
        const Rect.fromLTWH(28, 164, 84, 13),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const Color(0x668CA6C8),
      );
    for (var i = _tiers.length - 1; i >= 0; i--) {
      final tier = _tiers[i];
      final bounds = Rect.fromLTRB(
        _cx - tier.half,
        tier.top,
        _cx + tier.half,
        tier.base + 3,
      );
      canvas
        ..drawPath(
          _paths[i].shift(const Offset(0, 2)),
          Paint()..color = const Color(0xCC0C2C1C),
        )
        ..drawPath(
          _paths[i],
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF3F8F5F), Color(0xFF22633F), Color(0xFF123D27)],
            ).createShader(bounds),
        );
      final snow = Paint()..color = Colors.white.withValues(alpha: 0.9);
      for (final tip in _tips(tier)) {
        canvas.drawOval(
          Rect.fromCenter(
            center: tip - const Offset(0, 1.5),
            width: 7,
            height: 3,
          ),
          snow,
        );
      }
    }
    _lights(canvas);
    for (final ball in _balls) {
      final (light, deep) = _tones[ball.tone];
      final center = Offset(ball.x, ball.y);
      canvas.drawCircle(
        center,
        ball.r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.4),
            colors: [light, deep],
          ).createShader(Rect.fromCircle(center: center, radius: ball.r)),
      );
    }
    final glow = 0.5 + 0.5 * sin(2 * pi * clock.value * 5);
    canvas
      ..drawCircle(
        const Offset(_cx, 17),
        15,
        Paint()
          ..color = const Color(
            0xFFFFE3A0,
          ).withValues(alpha: 0.18 + 0.16 * glow),
      )
      ..drawPath(
        _star(const Offset(_cx, 17), 11, 4.6),
        Paint()..color = const Color(0xFFF2BF4B),
      )
      ..drawPath(
        _star(const Offset(_cx, 17), 5, 2.1),
        Paint()..color = const Color(0xFFFFFBE8),
      )
      ..restore();
  }

  void _lights(Canvas canvas) {
    var i = 0;
    for (final tier in _tiers.skip(1)) {
      final y = tier.base - 9;
      final half = tier.half * 0.72;
      final wire = Path()
        ..moveTo(_cx - half, y - 5)
        ..quadraticBezierTo(_cx, y + 9, _cx + half, y - 7);
      canvas.drawPath(
        wire,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7
          ..color = const Color(0xFFC9A35C),
      );
      final metric = wire.computeMetrics().first;
      final count = tier.tips;
      for (var k = 0; k < count; k++, i++) {
        final point = metric
            .getTangentForOffset(metric.length * (k + 0.5) / count)!
            .position;
        final lit =
            0.5 + 0.5 * sin(2 * pi * (clock.value * 5 + festiveNoise(i, 5)));
        const colors = [
          Color(0xFFFFF1C9),
          Color(0xFFFFD36B),
          Color(0xFFFFB3A8),
        ];
        final color = colors[i % 3];
        canvas
          ..drawCircle(
            point,
            4,
            Paint()..color = color.withValues(alpha: 0.35 * lit),
          )
          ..drawCircle(
            point,
            1.5,
            Paint()..color = color.withValues(alpha: 0.55 + 0.45 * lit),
          );
      }
    }
  }

  @override
  bool shouldRepaint(_TreePainter old) => old.dark != dark;
}
