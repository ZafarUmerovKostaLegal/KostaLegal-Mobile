import 'dart:math';

import 'package:flutter/material.dart';

double _rand(int seed, int n) {
  final x = sin(seed * 127.1 + n * 311.7) * 43758.5453;
  return x - x.floorToDouble();
}

class TileFrost extends StatelessWidget {
  const TileFrost({
    super.key,
    required this.seed,
    required this.radius,
    this.cap = false,
    this.frost = true,
  });

  final int seed;
  final double radius;
  final bool cap;
  final bool frost;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: TileFrostPainter(
            seed: seed,
            radius: radius,
            cap: cap,
            frost: frost,
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      ),
    ),
  );
}

class TileFrostPainter extends CustomPainter {
  const TileFrostPainter({
    required this.seed,
    required this.radius,
    required this.dark,
    this.cap = false,
    this.frost = true,
  });

  final int seed;
  final double radius;
  final bool cap;
  final bool frost;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (frost) {
      canvas
        ..save()
        ..clipRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
        );
      _frost(canvas, size);
      canvas.restore();
    }
    if (cap) _cap(canvas, size);
  }

  void _frost(Canvas canvas, Size size) {
    var n = 0;
    double r() => _rand(seed, ++n);
    final origin = Offset(size.width + 2, size.height + 2);
    final reach = Rect.fromCircle(center: origin, radius: 92);
    final strong = dark ? const Color(0xBFE2EEFF) : const Color(0xD9769CCE);
    final mid = dark ? const Color(0x6BBED4F5) : const Color(0x8C96B6E0);
    final haze = dark ? const Color(0x2996B9EB) : const Color(0x8CC4D8F2);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [haze, haze.withValues(alpha: 0)],
        ).createShader(reach),
    );
    Offset ray(Offset p, double angle, double length) =>
        p + Offset(cos(angle), sin(angle)) * length;
    final main = Path();
    final subs = Path();
    void line(Path path, Offset a, Offset b) => path
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy);
    for (var b = 0; b < 4; b++) {
      final span = (b + 0.5) / 4;
      final angle = pi + span * (pi / 2) + (r() - 0.5) * 0.12;
      final length = 38 + (1 - (span - 0.5).abs() * 1.2) * 38 + r() * 9;
      line(main, origin, ray(origin, angle, length));
      for (var t = 0.24; t < 0.9; t += 0.14) {
        final p = ray(origin, angle, length * t);
        final side = length * (1 - t) * 0.39;
        for (final sign in const [-1, 1]) {
          final direction = angle + sign * pi / 3;
          line(subs, p, ray(p, direction, side));
          if (side <= 11) continue;
          final q = ray(p, direction, side * 0.5);
          line(subs, q, ray(q, direction + pi / 3, side * 0.25));
          line(subs, q, ray(q, direction - pi / 3, side * 0.25));
        }
      }
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..shader = RadialGradient(
        colors: [strong, mid, mid.withValues(alpha: 0)],
        stops: const [0, 0.55, 1],
      ).createShader(reach);
    canvas
      ..drawPath(main, paint..strokeWidth = 1.2)
      ..drawPath(subs, paint..strokeWidth = 0.7);
  }

  void _cap(Canvas canvas, Size size) {
    final heap = 0.28 + _rand(seed, 1) * 0.44;
    final wave = _rand(seed, 2) * 2 * pi;
    double depth(double t) {
      final edge = min(1.0, min(t, 1 - t) / 0.16);
      final shape =
          0.42 +
          0.58 * exp(-pow((t - heap) / 0.26, 2)) +
          0.12 * sin(2 * pi * t * 1.6 + wave) +
          0.07 * sin(2 * pi * t * 3.4 + wave * 2);
      return 2.2 + 13 * (0.45 + 0.55 * edge) * max(0.15, shape);
    }

    const top = -2.5;
    final path = Path()
      ..moveTo(1, radius * 0.8)
      ..quadraticBezierTo(0, top, radius, top)
      ..lineTo(size.width - radius, top)
      ..quadraticBezierTo(size.width, top, size.width - 1, radius * 0.8);
    for (var i = 40; i >= 0; i--) {
      final t = i / 40;
      final x = 2 + (size.width - 4) * t;
      final corner = max(0.0, radius - min(x, size.width - x)) / radius;
      path.lineTo(x, depth(t) + corner * corner * radius * 0.5);
    }
    path.close();
    canvas
      ..drawPath(
        path.shift(const Offset(0, 1.5)),
        Paint()
          ..color = const Color(0x335A7AA6)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      )
      ..drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFDCE8F6)],
          ).createShader(Rect.fromLTWH(0, top, size.width, 22)),
      )
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const Color(0x528CA6C8),
      );
    for (var k = 0; k < 3; k++) {
      final x =
          radius +
          8 +
          (k + 0.15 + _rand(seed, 40 + k) * 0.7) *
              (size.width - 2 * radius - 16) /
              3;
      final from = depth(x / size.width) - 1;
      final length = 4 + _rand(seed, 45 + k) * 7;
      canvas.drawPath(
        Path()
          ..moveTo(x - 1.8, from)
          ..lineTo(x, from + length)
          ..lineTo(x + 1.8, from)
          ..close(),
        Paint()..color = const Color(0xE6D3E4F7),
      );
    }
  }

  @override
  bool shouldRepaint(TileFrostPainter old) =>
      old.seed != seed ||
      old.radius != radius ||
      old.cap != cap ||
      old.frost != frost ||
      old.dark != dark;
}
