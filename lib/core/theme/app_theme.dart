import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';

import '../platform/app_platform.dart';
import 'cupertino_theme.dart';
import 'system_ui.dart';

abstract final class AppTheme {
  static String? get fontFamily =>
      AppPlatform.isCupertino ? null : 'Montserrat';

  static const FlexSchemeColor _lightColors = FlexSchemeColor(
    primary: Color(0xFF4F46E5),
    primaryContainer: Color(0xFFE1E9F8),
    secondary: Color(0xFF38BDF8),
    secondaryContainer: Color(0xFFD6EFFF),
    tertiary: Color(0xFFE6282C),
    tertiaryContainer: Color(0xFFFDE8E8),
    appBarColor: Color(0xFFF0F2F5),
  );

  static const FlexSchemeColor _darkColors = FlexSchemeColor(
    primary: Color(0xFF818CF8),
    primaryContainer: Color(0xFF1E3A8A),
    secondary: Color(0xFF38BDF8),
    secondaryContainer: Color(0xFF0C4A6E),
    tertiary: Color(0xFFF87171),
    tertiaryContainer: Color(0xFF7F1D1D),
    appBarColor: Color(0xFF1A1C1E),
  );

  static ThemeData get light => _light(_lightColors);

  static ThemeData _light(FlexSchemeColor colors) {
    final theme = FlexThemeData.light(
      colors: colors,
      fontFamily: fontFamily,
      surfaceMode: FlexSurfaceMode.levelSurfacesLowScaffold,
      blendLevel: 0,
      subThemesData: const FlexSubThemesData(
        blendOnLevel: 0,
        inputDecoratorIsFilled: true,
        appBarBackgroundSchemeColor: SchemeColor.surface,
      ),
    );

    final colorScheme = AppPlatform.isCupertino
        ? CupertinoAppTheme.palette(theme.colorScheme)
        : theme.colorScheme;

    return _adapt(
      theme.copyWith(
        colorScheme: colorScheme,
        scaffoldBackgroundColor: AppPlatform.isCupertino
            ? CupertinoAppTheme.background(Brightness.light)
            : const Color(0xFFF5F6F8),
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: colorScheme.surface,
          foregroundColor: colorScheme.onSurface,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          systemOverlayStyle: AppSystemUi.lightOverlay,
        ),
        cardTheme: CardThemeData(
          color: colorScheme.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
        dividerTheme: DividerThemeData(
          color: colorScheme.outlineVariant,
          thickness: 1,
          space: 1,
        ),
        textTheme: _textTheme(
          theme.textTheme.apply(
            fontFamily: fontFamily,
            bodyColor: AppPlatform.isCupertino ? colorScheme.onSurface : null,
            displayColor: AppPlatform.isCupertino
                ? colorScheme.onSurface
                : null,
          ),
          colorScheme,
        ),
        primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: fontFamily),
      ),
    );
  }

  static ThemeData get dark => _dark(_darkColors);

  static ThemeData _dark(FlexSchemeColor colors) {
    final theme = FlexThemeData.dark(
      colors: colors,
      fontFamily: fontFamily,
      surfaceMode: FlexSurfaceMode.levelSurfacesLowScaffold,
      blendLevel: 4,
      subThemesData: const FlexSubThemesData(
        blendOnLevel: 8,
        inputDecoratorIsFilled: true,
        appBarBackgroundSchemeColor: SchemeColor.surface,
      ),
    );

    final colorScheme = AppPlatform.isCupertino
        ? CupertinoAppTheme.palette(theme.colorScheme)
        : theme.colorScheme;

    return _adapt(
      theme.copyWith(
        colorScheme: colorScheme,
        scaffoldBackgroundColor: AppPlatform.isCupertino
            ? CupertinoAppTheme.background(Brightness.dark)
            : const Color(0xFF121417),
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: colorScheme.surface,
          foregroundColor: colorScheme.onSurface,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          systemOverlayStyle: AppSystemUi.darkOverlay,
        ),
        cardTheme: CardThemeData(
          color: colorScheme.surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
        ),
        dividerTheme: DividerThemeData(
          color: colorScheme.outlineVariant,
          thickness: 1,
          space: 1,
        ),
        textTheme: _textTheme(
          theme.textTheme.apply(
            fontFamily: fontFamily,
            bodyColor: AppPlatform.isCupertino ? colorScheme.onSurface : null,
            displayColor: AppPlatform.isCupertino
                ? colorScheme.onSurface
                : null,
          ),
          colorScheme,
        ),
        primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: fontFamily),
      ),
    );
  }

  static ThemeData tinted({
    required Brightness brightness,
    required Color accent,
    required Color onAccent,
    required Color text,
    required Color muted,
    required Color surface,
    required Color surfaceLow,
    required Color surfaceHigh,
    required Color border,
    required Color outline,
  }) {
    final dark = brightness == Brightness.dark;
    final container = Color.alphaBlend(accent.withValues(alpha: 0.22), surface);
    final colors = (dark ? _darkColors : _lightColors).copyWith(
      primary: accent,
      primaryContainer: container,
      secondary: accent,
      secondaryContainer: container,
    );
    final base = dark ? _dark(colors) : _light(colors);
    final scheme = base.colorScheme.copyWith(
      primary: accent,
      onPrimary: onAccent,
      primaryContainer: container,
      onPrimaryContainer: text,
      secondary: accent,
      onSecondary: onAccent,
      secondaryContainer: container,
      onSecondaryContainer: text,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: muted,
      surfaceContainerLowest: surface,
      surfaceContainerLow: surfaceLow,
      surfaceContainer: surface,
      surfaceContainerHigh: surface,
      surfaceContainerHighest: surfaceHigh,
      outline: outline,
      outlineVariant: border,
      surfaceTint: accent,
    );
    return _adapt(
      base.copyWith(
        colorScheme: scheme,
        scaffoldBackgroundColor: surfaceLow,
        canvasColor: surface,
        dividerTheme: base.dividerTheme.copyWith(color: border),
        iconTheme: base.iconTheme.copyWith(color: text),
        textTheme: _textTheme(
          base.textTheme.apply(bodyColor: text, displayColor: text),
          scheme,
        ),
      ),
    );
  }

  static ThemeData _adapt(ThemeData theme) =>
      AppPlatform.isCupertino ? CupertinoAppTheme.shape(theme) : theme;

  static TextTheme _textTheme(TextTheme base, ColorScheme colorScheme) {
    return base.copyWith(
      headlineMedium: base.headlineMedium?.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
        height: 1.2,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: colorScheme.onSurfaceVariant,
        height: 1.5,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: colorScheme.onPrimary,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: colorScheme.onSurfaceVariant,
        height: 1.4,
      ),
    );
  }
}
