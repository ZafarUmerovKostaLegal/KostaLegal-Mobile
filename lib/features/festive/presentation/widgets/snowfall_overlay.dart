import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../festive_controller.dart';

class SnowfallHost extends StatelessWidget {
  const SnowfallHost({super.key});

  @override
  Widget build(BuildContext context) =>
      context.select<FestiveController, bool>((c) => c.visible)
      ? const IgnorePointer(
          child: ExcludeSemantics(
            child: RepaintBoundary(child: SnowfallOverlay()),
          ),
        )
      : const SizedBox.shrink();
}

class SnowfallOverlay extends StatefulWidget {
  const SnowfallOverlay({super.key});

  @override
  State<SnowfallOverlay> createState() => _SnowfallOverlayState();
}

class _SnowfallOverlayState extends State<SnowfallOverlay>
    with SingleTickerProviderStateMixin {
  final _scene = SnowScene();
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final seconds = (elapsed - _last).inMicroseconds / 1e6;
      _last = elapsed;
      _scene.step(min(0.05, max(0, seconds)));
    })..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scene.configure(
      MediaQuery.sizeOf(context),
      calm: MediaQuery.disableAnimationsOf(context),
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scene.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _SnowPainter(
      _scene,
      dark: Theme.of(context).brightness == Brightness.dark,
    ),
  );
}

class _Flake {
  _Flake(this.layer);

  final int layer;
  double x = 0;
  double y = 0;
  double size = 0;
  double speed = 0;
  double alpha = 0;
  double angle = 0;
  double spin = 0;
  double swing = 0;
  double pace = 0;
  double phase = 0;
  bool crystal = false;
}

int snowflakeCount(double width) => switch (width) {
  >= 1024 => 70,
  >= 768 => 46,
  _ => 28,
};

class SnowScene extends ChangeNotifier {
  SnowScene([Random? random]) : _random = random ?? Random();

  static const _depth = [0.45, 0.75, 1.0];

  final Random _random;
  final List<_Flake> _flakes = [];
  Size _size = Size.zero;
  bool _calm = false;
  double _time = 0;
  double _gust = 0;
  double _gustTarget = 0;
  double _gustTimer = 12;

  int get count => _flakes.length;

  double _between(double a, double b) => a + _random.nextDouble() * (b - a);

  void configure(Size size, {bool calm = false}) {
    if (size.isEmpty) return;
    _calm = calm;
    final wanted = calm
        ? snowflakeCount(size.width) ~/ 2
        : snowflakeCount(size.width);
    if (_size.width > 0 && _size.width != size.width) {
      for (final flake in _flakes) {
        flake.x *= size.width / _size.width;
      }
    }
    _size = size;
    while (_flakes.length > wanted) {
      _flakes.removeLast();
    }
    while (_flakes.length < wanted) {
      final roll = _random.nextDouble();
      final flake = _Flake(
        roll < 0.46
            ? 0
            : roll < 0.8
            ? 1
            : 2,
      );
      _reset(flake, initial: true);
      _flakes.add(flake);
    }
    _flakes.sort((a, b) => a.layer.compareTo(b.layer));
  }

  void _reset(_Flake f, {bool initial = false}) {
    switch (f.layer) {
      case 0:
        f.crystal = false;
        f.size = _between(2.5, 4.5);
        f.speed = _between(20, 32);
        f.alpha = _between(0.4, 0.62);
      case 1:
        f.crystal = _random.nextDouble() < 0.25;
        f.size = f.crystal ? _between(9, 13) : _between(4, 6.5);
        f.speed = _between(34, 52);
        f.alpha = _between(0.62, 0.85);
      default:
        f.crystal = _random.nextDouble() < 0.45;
        f.size = f.crystal ? _between(12, 18) : _between(6, 8.5);
        f.speed = _between(52, 76);
        f.alpha = _between(0.78, 0.95);
    }
    f.x = _between(-30, _size.width + 30);
    f.y = initial ? _between(-20, _size.height) : -f.size - _between(0, 60);
    f.angle = _between(0, 2 * pi);
    f.spin = f.crystal ? _between(0.3, 1.1) * (_random.nextBool() ? 1 : -1) : 0;
    f.swing = _between(6, 16) * _depth[f.layer];
    f.pace = _between(0.5, 1.2);
    f.phase = _between(0, 2 * pi);
  }

  void step(double dt) {
    if (_flakes.isEmpty || dt <= 0) return;
    _time += dt;
    _gustTimer -= dt;
    if (_gustTimer <= 0) {
      final calmNow = _gustTarget == 0;
      _gustTarget = calmNow
          ? _between(28, 46) * (_random.nextBool() ? 1 : -1)
          : 0;
      _gustTimer = calmNow ? _between(2.5, 4.5) : _between(12, 24);
    }
    _gust += (_gustTarget - _gust) * min(1, dt * 0.8);
    final wind = _calm
        ? 0.0
        : 9 * sin(_time * 0.11) + 12 * sin(_time * 0.037 + 1.3) + _gust;
    final pace = _calm ? 0.4 : 1.0;
    for (final f in _flakes) {
      final sway = f.swing * f.pace * cos(_time * f.pace + f.phase);
      f.x += (wind * _depth[f.layer] + sway * pace) * dt;
      f.y += f.speed * pace * dt;
      f.angle += f.spin * pace * dt;
      if (f.x < -60) f.x += _size.width + 120;
      if (f.x > _size.width + 60) f.x -= _size.width + 120;
      if (f.y > _size.height + f.size) _reset(f);
    }
    notifyListeners();
  }
}

Path snowCrystalPath(double radius) {
  final path = Path();
  for (var k = 0; k < 6; k++) {
    final a = k * pi / 3;
    path
      ..moveTo(0, 0)
      ..lineTo(cos(a) * radius, sin(a) * radius);
    for (final (at, length) in const [(0.48, 0.3), (0.74, 0.2)]) {
      final bx = cos(a) * radius * at;
      final by = sin(a) * radius * at;
      for (final side in const [-1, 1]) {
        final b = a + side * pi / 3.2;
        path
          ..moveTo(bx, by)
          ..lineTo(
            bx + cos(b) * radius * length,
            by + sin(b) * radius * length,
          );
      }
    }
  }
  return path;
}

final _crystal = snowCrystalPath(10);

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.scene, {required this.dark}) : super(repaint: scene);

  final SnowScene scene;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rim = Paint();
    final core = Paint();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final f in scene._flakes) {
      if (f.crystal) {
        canvas
          ..save()
          ..translate(f.x, f.y)
          ..rotate(f.angle)
          ..scale(f.size / 25);
        if (!dark) {
          canvas.drawPath(
            _crystal,
            line
              ..strokeWidth = 2.6
              ..color = Color.fromRGBO(112, 142, 184, 0.75 * f.alpha),
          );
        }
        canvas
          ..drawPath(
            _crystal,
            line
              ..strokeWidth = 1.3
              ..color = Color.fromRGBO(255, 255, 255, f.alpha),
          )
          ..restore();
        continue;
      }
      final center = Offset(f.x, f.y);
      canvas
        ..drawCircle(
          center,
          f.size / 2,
          rim
            ..color = dark
                ? Color.fromRGBO(200, 220, 245, 0.4 * f.alpha)
                : Color.fromRGBO(140, 166, 200, 0.55 * f.alpha),
        )
        ..drawCircle(
          center,
          f.size * 0.36,
          core..color = Color.fromRGBO(255, 255, 255, f.alpha),
        );
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.dark != dark;
}
