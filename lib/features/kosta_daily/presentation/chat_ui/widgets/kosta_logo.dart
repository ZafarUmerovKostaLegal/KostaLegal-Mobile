import 'package:flutter/material.dart';

const Color kBrandRed = Color(0xFFE6282C);

class KostaLogo extends StatelessWidget {
  const KostaLogo({super.key, this.height = 48, this.color = kBrandRed});

  final double height;
  final Color color;

  static const double _w = 143;
  static const double _h = 209;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: height * _w / _h,
      height: height,
      child: CustomPaint(painter: _LogoPainter(color)),
    );
  }
}

class KostaBadge extends StatelessWidget {
  const KostaBadge({
    super.key,
    this.size = 56,
    this.background = Colors.white,
    this.color = kBrandRed,
  });

  final double size;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: KostaLogo(height: size * 0.62, color: color),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.color);

  final Color color;

  static final List<Path> _paths = [
    Path()
      ..moveTo(125.2, 144.6)
      ..cubicTo(125.2, 114.8, 101, 90.6001, 71.1999, 90.6001)
      ..cubicTo(41.3999, 90.6001, 17.1999, 114.8, 17.1999, 144.6)
      ..cubicTo(17.1999, 174.4, 41.3999, 198.6, 71.1999, 198.6)
      ..cubicTo(101, 198.6, 125.2, 174.5, 125.2, 144.6)
      ..close()
      ..moveTo(134.7, 144.6)
      ..cubicTo(134.7, 179.7, 106.3, 208.1, 71.1999, 208.1)
      ..cubicTo(36.0999, 208.1, 7.69995, 179.7, 7.69995, 144.6)
      ..cubicTo(7.69995, 109.5, 36.0999, 81.1001, 71.1999, 81.1001)
      ..cubicTo(106.2, 81.2001, 134.7, 109.6, 134.7, 144.6)
      ..close(),
    Path()
      ..moveTo(107.7, 144.6)
      ..cubicTo(107.7, 124.4, 91.4001, 108.1, 71.2001, 108.1)
      ..cubicTo(51.0001, 108.1, 34.7001, 124.4, 34.7001, 144.6)
      ..cubicTo(34.7001, 164.8, 51.0001, 181.1, 71.2001, 181.1)
      ..cubicTo(91.3001, 181.1, 107.7, 164.8, 107.7, 144.6)
      ..close()
      ..moveTo(117.1, 144.6)
      ..cubicTo(117.1, 170, 96.5001, 190.6, 71.1001, 190.6)
      ..cubicTo(45.7001, 190.6, 25.1001, 170, 25.1001, 144.6)
      ..cubicTo(25.1001, 119.2, 45.7001, 98.6001, 71.1001, 98.6001)
      ..cubicTo(96.6001, 98.7001, 117.1, 119.2, 117.1, 144.6)
      ..close(),
    Path()
      ..moveTo(0, 71.1)
      ..lineTo(71.2, 0)
      ..lineTo(142.3, 71.1)
      ..lineTo(128.9, 71.1)
      ..lineTo(71.2, 13.4)
      ..lineTo(13.4, 71.1)
      ..lineTo(0, 71.1)
      ..close(),
    Path()
      ..moveTo(25.6001, 71.1001)
      ..lineTo(71.2001, 25.6001)
      ..lineTo(116.7, 71.1001)
      ..lineTo(103.3, 71.1001)
      ..lineTo(71.2001, 39.0001)
      ..lineTo(39.0001, 71.1001)
      ..lineTo(25.6001, 71.1001)
      ..close(),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / KostaLogo._w, size.height / KostaLogo._h);
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true;
    for (final p in _paths) {
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.color != color;
}
