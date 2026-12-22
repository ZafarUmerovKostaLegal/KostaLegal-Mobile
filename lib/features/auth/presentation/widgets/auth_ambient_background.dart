import 'package:flutter/material.dart';

class AuthAmbientBackground extends StatelessWidget {
  const AuthAmbientBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ColoredBox(
      color: colorScheme.surfaceContainerLowest,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -80,
            right: -60,
            child: _BlurOrb(
              size: 220,
              color: colorScheme.secondary.withValues(alpha: 0.15),
            ),
          ),
          Positioned(
            bottom: -100,
            left: -80,
            child: _BlurOrb(
              size: 260,
              color: colorScheme.primary.withValues(alpha: 0.12),
            ),
          ),
          if (child != null) child!,
        ],
      ),
    );
  }
}

class _BlurOrb extends StatelessWidget {
  const _BlurOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }
}
