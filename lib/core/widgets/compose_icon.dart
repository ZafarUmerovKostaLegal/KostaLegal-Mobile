import 'package:flutter/widgets.dart';

class ComposeIcon extends StatelessWidget {
  const ComposeIcon({super.key, this.size = 22, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ComposePainter(color),
    );
  }
}

class _ComposePainter extends CustomPainter {
  const _ComposePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const corner = Radius.circular(3);
    final sheet = Path()
      ..moveTo(12, 4)
      ..lineTo(6, 4)
      ..arcToPoint(const Offset(3, 7), radius: corner, clockwise: false)
      ..lineTo(3, 18)
      ..arcToPoint(const Offset(6, 21), radius: corner, clockwise: false)
      ..lineTo(17, 21)
      ..arcToPoint(const Offset(20, 18), radius: corner, clockwise: false)
      ..lineTo(20, 12);
    const tip = Radius.circular(2.05);
    final pencil = Path()
      ..moveTo(18.1, 2.9)
      ..arcToPoint(const Offset(21.1, 5.9), radius: tip)
      ..lineTo(12.3, 14.7)
      ..lineTo(8.4, 15.6)
      ..lineTo(9.3, 11.7)
      ..close();
    canvas
      ..drawPath(sheet, paint)
      ..drawPath(pencil, paint);
  }

  @override
  bool shouldRepaint(_ComposePainter oldDelegate) => oldDelegate.color != color;
}
