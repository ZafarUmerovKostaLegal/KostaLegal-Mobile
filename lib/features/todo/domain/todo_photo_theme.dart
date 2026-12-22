import 'dart:math' as math;

import 'package:equatable/equatable.dart';

const todoPhotoSampleSize = 56;

class TodoPhotoPalette extends Equatable {
  const TodoPhotoPalette({
    required this.dark,
    required this.accent,
    required this.onAccent,
    required this.text,
    required this.muted,
    required this.surface,
    required this.column,
    required this.raised,
    required this.border,
    required this.outline,
  });

  final bool dark;
  final int accent;
  final int onAccent;
  final int text;
  final int muted;
  final int surface;
  final int column;
  final int raised;
  final int border;
  final int outline;

  @override
  List<Object?> get props => [
    dark,
    accent,
    onAccent,
    text,
    muted,
    surface,
    column,
    raised,
    border,
    outline,
  ];
}

typedef _Hsl = ({double h, double s, double l});

int _rgb(num r, num g, num b) {
  int channel(num v) => v.round().clamp(0, 255);
  return 0xFF000000 | channel(r) << 16 | channel(g) << 8 | channel(b);
}

double _luminance(num r, num g, num b) {
  double linear(num v) {
    final c = v / 255;
    return c <= 0.04045
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b);
}

double _colorLuminance(int color) =>
    _luminance(color >> 16 & 0xFF, color >> 8 & 0xFF, color & 0xFF);

double todoContrast(int a, int b) {
  final first = _colorLuminance(a);
  final second = _colorLuminance(b);
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

_Hsl _toHsl(num red, num green, num blue) {
  final r = red / 255;
  final g = green / 255;
  final b = blue / 255;
  final max = math.max(r, math.max(g, b));
  final min = math.min(r, math.min(g, b));
  final d = max - min;
  final l = (max + min) / 2;
  if (d == 0) return (h: 0, s: 0, l: l);
  final h = max == r
      ? (g - b) / d + (g < b ? 6 : 0)
      : max == g
      ? (b - r) / d + 2
      : (r - g) / d + 4;
  return (h: h * 60, s: d / (1 - (2 * l - 1).abs()), l: l);
}

int _fromHsl(double h, double s, double l) {
  double channel(double n) {
    final k = (n + h / 30) % 12;
    final a = s * math.min(l, 1 - l);
    return 255 * (l - a * math.max(-1, math.min(k - 3, math.min(9 - k, 1))));
  }

  return _rgb(channel(0), channel(8), channel(4));
}

int _readable(int accent, List<int> backgrounds, {required bool dark}) {
  final hsl = _toHsl(accent >> 16 & 0xFF, accent >> 8 & 0xFF, accent & 0xFF);
  var color = accent;
  var l = hsl.l;
  while (backgrounds.any((b) => todoContrast(color, b) < 4.5) &&
      l > 0.02 &&
      l < 0.98) {
    l += dark ? 0.02 : -0.02;
    color = _fromHsl(hsl.h, hsl.s, l.clamp(0, 1));
  }
  return color;
}

TodoPhotoPalette deriveTodoPhotoPalette(List<int> rgba) {
  var red = 0;
  var green = 0;
  var blue = 0;
  var count = 0;
  var bestScore = -1.0;
  var best = (r: 37, g: 99, b: 235);
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 220) continue;
    final r = rgba[i];
    final g = rgba[i + 1];
    final b = rgba[i + 2];
    red += r;
    green += g;
    blue += b;
    count++;
    final saturation = _toHsl(r, g, b).s;
    final light = _luminance(r, g, b);
    if (saturation <= 0.25 || light <= 0.12 || light >= 0.92) continue;
    final score =
        saturation * 1.4 + (1 - (light - 0.55).abs() * 1.6).clamp(0.0, 1.0);
    if (score > bestScore) {
      bestScore = score;
      best = (r: r, g: g, b: b);
    }
  }
  final r = count == 0 ? 240.0 : red / count;
  final g = count == 0 ? 243.0 : green / count;
  final b = count == 0 ? 246.0 : blue / count;
  final dark = _luminance(r, g, b) < 0.42;
  final hsl = _toHsl(r, g, b);
  final tone = (hsl.s * 0.38 + 0.04).clamp(0.0, 1.0);
  int chrome(double l) => _fromHsl(hsl.h, tone, l);
  final surface = dark ? chrome(0.135) : 0xFFFFFFFF;
  final column = dark ? chrome(0.096) : 0xFFE8EAED;
  final accent = _readable(_rgb(best.r * 0.86, best.g * 0.86, best.b * 0.86), [
    surface,
    column,
  ], dark: dark);
  const ink = 0xFF0F172A;
  const white = 0xFFFFFFFF;
  return TodoPhotoPalette(
    dark: dark,
    accent: accent,
    onAccent: todoContrast(accent, white) >= todoContrast(accent, ink)
        ? white
        : ink,
    text: dark ? 0xFFF1F5F9 : ink,
    muted: dark ? 0xFFC9D1DB : 0xFF565D6B,
    surface: surface,
    column: column,
    raised: dark ? chrome(0.2) : 0xFFDCE0E6,
    border: dark ? chrome(0.3) : 0xFFD3D8DF,
    outline: dark ? 0xFF94A3B8 : 0xFF7C8796,
  );
}
