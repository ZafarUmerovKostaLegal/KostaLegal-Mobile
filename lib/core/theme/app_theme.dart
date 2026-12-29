import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';

import '../platform/app_platform.dart';
import 'cupertino_theme.dart';
import 'system_ui.dart';

abstract final class AppTheme {
  static const double controlRadius = 12;
  static const Color brand = Color(0xFF4F46E5);

  static String? get fontFamily =>
      AppPlatform.isCupertino ? null : 'Montserrat';

  static const FlexSchemeColor _lightColors = FlexSchemeColor(
    primary: brand,
    primaryContainer: Color(0xFFE1E9F8),
    secondary: Color(0xFF38BDF8),
    secondaryContainer: Color(0xFFE8E7FB),
    tertiary: Color(0xFFE6282C),
    tertiaryContainer: Color(0xFFFDE8E8),
    appBarColor: Color(0xFFF0F2F5),
  );

  static const FlexSchemeColor _darkColors = FlexSchemeColor(
    primary: Color(0xFF818CF8),
    primaryContainer: Color(0xFF1E3A8A),
    secondary: Color(0xFF38BDF8),
    secondaryContainer: Color(0xFF312E63),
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

  static ThemeData accented(Brightness brightness, Color accent) {
    final isDark = brightness == Brightness.dark;
    if (accent == brand) return isDark ? dark : light;
    final tone = isDark ? Color.lerp(accent, Colors.white, 0.5)! : accent;
    final container = isDark
        ? Color.lerp(accent, Colors.black, 0.35)!
        : Color.lerp(accent, Colors.white, 0.86)!;
    final colors = (isDark ? _darkColors : _lightColors).copyWith(
      primary: tone,
      primaryContainer: container,
      secondaryContainer: container,
    );
    return isDark ? _dark(colors) : _light(colors);
  }

  static ThemeData adapt(ThemeData base) => _adapt(base);

  static ThemeData _adapt(ThemeData base) {
    final theme = _controls(base);
    return AppPlatform.isCupertino ? CupertinoAppTheme.shape(theme) : theme;
  }

  static ThemeData _controls(ThemeData base) {
    final scheme = base.colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(controlRadius),
    );
    final button = ButtonStyle(
      shape: WidgetStatePropertyAll(shape),
      minimumSize: const WidgetStatePropertyAll(Size(64, 44)),
      elevation: const WidgetStatePropertyAll(0),
      textStyle: WidgetStatePropertyAll(
        TextStyle(
          fontFamily: fontFamily,
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    OutlineInputBorder field(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: color, width: width),
        );
    return base.copyWith(
      chipTheme: _chips(scheme),
      appBarTheme: base.appBarTheme.copyWith(
        titleSpacing: 4,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          height: 1.25,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: button),
      elevatedButtonTheme: ElevatedButtonThemeData(style: button),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: button.copyWith(
          side: WidgetStatePropertyAll(
            BorderSide(color: scheme.outlineVariant),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(shape),
          textStyle: button.textStyle,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: scheme.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
        border: field(scheme.outlineVariant),
        enabledBorder: field(scheme.outlineVariant),
        disabledBorder: field(scheme.outlineVariant.withValues(alpha: 0.6)),
        focusedBorder: field(scheme.primary, 1.4),
        errorBorder: field(scheme.error),
        focusedErrorBorder: field(scheme.error, 1.4),
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 2,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          height: 1.35,
          fontWeight: FontWeight.w500,
          color: scheme.onInverseSurface,
        ),
        shape: shape,
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      popupMenuTheme: base.popupMenuTheme.copyWith(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      listTileTheme: base.listTileTheme.copyWith(shape: shape),
    );
  }

  static ChipThemeData _chips(ColorScheme scheme) {
    final tint = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.12),
      scheme.surface,
    );
    return ChipThemeData(
      showCheckmark: false,
      backgroundColor: scheme.surface,
      selectedColor: tint,
      secondarySelectedColor: tint,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      labelPadding: const EdgeInsets.symmetric(horizontal: 7),
      shape: const StadiumBorder(),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected)
              ? scheme.primary.withValues(alpha: 0.5)
              : scheme.outlineVariant,
        ),
      ),
      labelStyle: TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        height: 1.2,
        fontWeight: FontWeight.w600,
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? scheme.onSurface.withValues(alpha: 0.38)
              : states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
      ),
    );
  }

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
