import 'dart:math';

import 'package:flutter/material.dart';

double snowDune(double u, double seed) {
  final v =
      0.5 +
      0.26 * sin(2 * pi * u * 1.25 + seed) +
      0.16 * sin(2 * pi * u * 3.1 + seed * 2.3) +
      0.07 * sin(2 * pi * u * 7.4 + seed * 3.7);
  return v.clamp(0.14, 1.0);
}

class SnowBank extends StatelessWidget {
  const SnowBank({super.key, this.height = 14});

  final double height;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(seconds: 24),
        curve: Curves.easeInOut,
        builder: (context, grown, _) => CustomPaint(
          size: Size(double.infinity, height * 1.4),
          painter: _BankPainter(
            height: height * grown,
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      ),
    ),
  );
}

class _BankPainter extends CustomPainter {
  const _BankPainter({required this.height, required this.dark});

  final double height;
  final bool dark;

  Path _pile(Size size, double peak, double seed) {
    final path = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width + 4; x += 4) {
      path.lineTo(x, size.height - peak * snowDune(x / size.width, seed));
    }
    return path
      ..lineTo(size.width + 4, size.height)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (height <= 0 || size.width <= 0) return;
    final front = _pile(size, height, 1.4);
    canvas
      ..drawPath(
        _pile(size, height * 1.35, 4.1),
        Paint()
          ..color = dark ? const Color(0x55C8D8F0) : const Color(0xAADDE8F5),
      )
      ..drawPath(
        front,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [Colors.white, Color(0xF2C8D8EE)]
                : const [Colors.white, Color(0xF5D0DEF0)],
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        front,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = dark ? const Color(0x66FFFFFF) : const Color(0x528CA6C8),
      );
  }

  @override
  bool shouldRepaint(_BankPainter old) =>
      old.height != height || old.dark != dark;
}
