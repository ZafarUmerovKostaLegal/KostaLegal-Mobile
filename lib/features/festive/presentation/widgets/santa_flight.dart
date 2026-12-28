import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class SantaFlight extends StatefulWidget {
  const SantaFlight({super.key});

  @override
  State<SantaFlight> createState() => _SantaFlightState();
}

class _SantaFlightState extends State<SantaFlight>
    with SingleTickerProviderStateMixin {
  static const _width = 230.0;
  static const _height = _width * 106 / 420;
  static const _seconds = 34;
  static const _wait = 0.1;

  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: _seconds),
  );

  static final _frames = [
    for (final name in const ['a', 'b'])
      SvgPicture.asset(
        'assets/icons/santa_flight_$name.svg',
        width: _width,
        height: _height,
      ),
  ];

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
        child: SizedBox(
          height: _height + 12,
          child: LayoutBuilder(
            builder: (context, box) => AnimatedBuilder(
              animation: _clock,
              builder: (context, _) {
                final seconds = _clock.value * _seconds;
                final way = (_clock.value - _wait) / (1 - _wait);
                if (way <= 0) return const SizedBox.expand();
                final left =
                    box.maxWidth + 40 - way * (box.maxWidth + _width + 80);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: left,
                      top: 6 + 5 * sin(seconds * 2 * pi / 4.8),
                      child: IndexedStack(
                        index: (seconds / 0.31).floor() % 2,
                        children: _frames,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}
