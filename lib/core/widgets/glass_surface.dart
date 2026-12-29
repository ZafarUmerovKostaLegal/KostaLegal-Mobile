import 'dart:ui';

import 'package:flutter/material.dart';

import '../platform/app_platform.dart';
import 'liquid_glass.dart';

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.height,
    required this.child,
    this.width,
    this.radius,
  });

  final double height;
  final double? width;
  final double? radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (AppPlatform.isCupertino) {
      return LiquidGlass(width: width, height: height, child: child);
    }
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(this.radius ?? height / 2);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.32 : 0.10),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter.grouped(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: dark
                  ? scheme.surfaceContainerHighest.withValues(alpha: 0.72)
                  : scheme.surface.withValues(alpha: 0.78),
              borderRadius: radius,
              border: Border.all(
                color: dark
                    ? Colors.white.withValues(alpha: 0.12)
                    : scheme.outlineVariant.withValues(alpha: 0.8),
              ),
            ),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}

class BottomFade extends StatelessWidget {
  const BottomFade({super.key});

  @override
  Widget build(BuildContext context) {
    final background = Theme.of(context).scaffoldBackgroundColor;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              background.withValues(alpha: 0),
              background.withValues(
                alpha: AppPlatform.isCupertino ? 0.6 : 0.92,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
