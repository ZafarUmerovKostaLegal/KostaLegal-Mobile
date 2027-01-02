import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

abstract final class LiquidGlassShader {
  static const asset = 'shaders/liquid_glass.frag';

  static final program = ValueNotifier<ui.FragmentProgram?>(null);

  static Future<void> load() async {
    if (program.value != null || !ui.ImageFilter.isShaderFilterSupported) {
      return;
    }
    try {
      program.value = await ui.FragmentProgram.fromAsset(asset);
    } on Exception catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'liquid glass',
        ),
      );
    }
  }
}

enum LiquidGlassStyle { regular, thick }

class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.radius = 999,
    this.style = LiquidGlassStyle.regular,
    this.color,
    this.width,
    this.height,
    this.shadow = true,
  });

  final Widget child;
  final double radius;
  final LiquidGlassStyle style;
  final Color? color;
  final double? width;
  final double? height;
  final bool shadow;

  Color _tint(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (color case final color?) {
      return color.withValues(alpha: color.a * 0.86);
    }
    final base = dark ? const Color(0xFF1F1F22) : Colors.white;
    if (MediaQuery.highContrastOf(context)) return base;
    return base.withValues(alpha: dark ? 0.52 : 0.58);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = _tint(context);
    final content = SizedBox(
      width: width,
      height: height,
      child: Material(type: MaterialType.transparency, child: child),
    );
    return CustomPaint(
      painter: shadow ? _GlassShadowPainter(radius: radius, dark: dark) : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: style == LiquidGlassStyle.thick
            ? _SolidGlass(radius: radius, dark: dark, child: content)
            : ValueListenableBuilder(
                valueListenable: LiquidGlassShader.program,
                child: content,
                builder: (context, program, child) => program == null
                    ? _FrostedGlass(
                        radius: radius,
                        tint: tint,
                        dark: dark,
                        child: child!,
                      )
                    : _RefractiveGlass(
                        program: program,
                        settings: LiquidGlassSettings(
                          radius: radius,
                          tint: tint,
                          blur: 5,
                          rim: dark ? 0.34 : 0.55,
                        ),
                        child: child,
                      ),
              ),
      ),
    );
  }
}

class _SolidGlass extends StatelessWidget {
  const _SolidGlass({
    required this.radius,
    required this.dark,
    required this.child,
  });

  final double radius;
  final bool dark;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: dark ? const Color(0xFF1F1F22) : Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        width: 0.8,
        color: Colors.white.withValues(alpha: dark ? 0.16 : 0.7),
      ),
    ),
    child: child,
  );
}

class _FrostedGlass extends StatelessWidget {
  const _FrostedGlass({
    required this.radius,
    required this.tint,
    required this.dark,
    required this.child,
  });

  final double radius;
  final Color tint;
  final bool dark;
  final Widget child;

  @override
  Widget build(BuildContext context) => BackdropFilter(
    filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: tint.withValues(alpha: (tint.a + 0.14).clamp(0, 1)),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          width: 0.8,
          color: Colors.white.withValues(alpha: dark ? 0.16 : 0.7),
        ),
      ),
      child: child,
    ),
  );
}

class _GlassShadowPainter extends CustomPainter {
  const _GlassShadowPainter({required this.radius, required this.dark});

  final double radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    ).scaleRadii();
    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect((Offset.zero & size).inflate(60)),
      Path()..addRRect(shape),
    );
    canvas
      ..save()
      ..clipPath(outside)
      ..drawRRect(
        shape.shift(const Offset(0, 6)),
        Paint()
          ..color = Colors.black.withValues(alpha: dark ? 0.38 : 0.11)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawRRect(
        shape.inflate(0.5),
        Paint()..color = Colors.black.withValues(alpha: dark ? 0.3 : 0.06),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GlassShadowPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.dark != dark;
}

@immutable
class LiquidGlassSettings {
  const LiquidGlassSettings({
    required this.radius,
    required this.tint,
    required this.blur,
    required this.rim,
    this.depth = 16,
    this.refraction = 26,
    this.dispersion = 0.16,
    this.saturation = 1.35,
  });

  final double radius;
  final Color tint;
  final double blur;
  final double rim;
  final double depth;
  final double refraction;
  final double dispersion;
  final double saturation;

  void apply(ui.FragmentShader shader, Rect rect, double scale) {
    final values = [
      0.0,
      0.0,
      rect.left,
      rect.top,
      rect.width,
      rect.height,
      radius * scale,
      depth * scale,
      refraction * scale,
      dispersion,
      blur * scale,
      saturation,
      tint.r,
      tint.g,
      tint.b,
      tint.a,
      rim,
    ];
    for (final (index, value) in values.indexed) {
      shader.setFloat(index, value);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is LiquidGlassSettings &&
      other.radius == radius &&
      other.tint == tint &&
      other.blur == blur &&
      other.rim == rim &&
      other.depth == depth &&
      other.refraction == refraction &&
      other.dispersion == dispersion &&
      other.saturation == saturation;

  @override
  int get hashCode => Object.hash(
    radius,
    tint,
    blur,
    rim,
    depth,
    refraction,
    dispersion,
    saturation,
  );
}

class _RefractiveGlass extends SingleChildRenderObjectWidget {
  const _RefractiveGlass({
    required this.program,
    required this.settings,
    required super.child,
  });

  final ui.FragmentProgram program;
  final LiquidGlassSettings settings;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRefractiveGlass(program.fragmentShader(), settings);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRefractiveGlass renderObject,
  ) => renderObject.settings = settings;
}

class _RenderRefractiveGlass extends RenderProxyBox {
  _RenderRefractiveGlass(this._shader, this._settings);

  final ui.FragmentShader _shader;

  LiquidGlassSettings _settings;
  set settings(LiquidGlassSettings value) {
    if (value == _settings) return;
    _settings = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final glass = switch (layer) {
      final _LiquidGlassLayer layer => layer,
      _ => _LiquidGlassLayer(_shader),
    };
    glass
      ..area = offset & size
      ..settings = _settings;
    context.pushLayer(glass, super.paint, offset);
    layer = glass;
  }

  @override
  void dispose() {
    super.dispose();
    _shader.dispose();
  }
}

class _LiquidGlassLayer extends ContainerLayer {
  _LiquidGlassLayer(this.shader);

  final ui.FragmentShader shader;
  Rect area = Rect.zero;
  late LiquidGlassSettings settings;

  @override
  bool get alwaysNeedsAddToScene => true;

  Matrix4 _toScreen() {
    final path = <Layer>[this];
    for (var node = parent; node != null; node = node.parent) {
      path.add(node);
    }
    final matrix = Matrix4.identity();
    for (var i = path.length - 1; i > 0; i--) {
      (path[i] as ContainerLayer).applyTransform(path[i - 1], matrix);
    }
    return matrix;
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final rect = MatrixUtils.transformRect(_toScreen(), area);
    if (area.isEmpty || rect.isEmpty || !rect.isFinite) {
      engineLayer = null;
      addChildrenToScene(builder);
      return;
    }
    settings.apply(shader, rect, rect.width / area.width);
    engineLayer = builder.pushBackdropFilter(
      ui.ImageFilter.shader(shader),
      oldLayer: engineLayer as ui.BackdropFilterEngineLayer?,
    );
    addChildrenToScene(builder);
    builder.pop();
  }
}
