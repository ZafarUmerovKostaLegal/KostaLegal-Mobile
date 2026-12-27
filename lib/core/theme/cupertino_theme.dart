import 'package:flutter/cupertino.dart' show CupertinoThemeData;
import 'package:flutter/material.dart';

abstract final class CupertinoAppTheme {
  static const double cardRadius = 20;
  static const double fieldRadius = 14;

  static ColorScheme palette(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark
      ? scheme.copyWith(
          surface: const Color(0xFF1C1C1E),
          onSurface: const Color(0xFFF5F5F7),
          onSurfaceVariant: const Color(0xFFA1A1A8),
          surfaceContainerLowest: const Color(0xFF1C1C1E),
          surfaceContainerLow: const Color(0xFF1C1C1E),
          surfaceContainer: const Color(0xFF242426),
          surfaceContainerHigh: const Color(0xFF2C2C2E),
          surfaceContainerHighest: const Color(0xFF3A3A3C),
          outline: const Color(0xFF545458),
          outlineVariant: const Color(0xFF2F2F32),
          error: const Color(0xFFFF453A),
          onError: Colors.white,
          surfaceTint: Colors.transparent,
        )
      : scheme.copyWith(
          surface: Colors.white,
          onSurface: const Color(0xFF1C1C1E),
          onSurfaceVariant: const Color(0xFF6C6C70),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFF7F7FA),
          surfaceContainer: const Color(0xFFF2F2F7),
          surfaceContainerHigh: const Color(0xFFECECF1),
          surfaceContainerHighest: const Color(0xFFE5E5EA),
          outline: const Color(0xFFC6C6C8),
          outlineVariant: const Color(0xFFE5E5EA),
          error: const Color(0xFFE5281F),
          onError: Colors.white,
          surfaceTint: Colors.transparent,
        );

  static Color background(Brightness brightness) =>
      brightness == Brightness.dark ? Colors.black : const Color(0xFFF2F2F7);

  static ThemeData shape(ThemeData theme) {
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final fill = dark
        ? const Color(0xFF767680).withValues(alpha: 0.24)
        : const Color(0xFF767680).withValues(alpha: 0.12);
    const capsule = ButtonStyle(
      shape: WidgetStatePropertyAll(StadiumBorder()),
      elevation: WidgetStatePropertyAll(0),
      splashFactory: NoSplash.splashFactory,
    );
    final field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(fieldRadius),
      borderSide: BorderSide.none,
    );
    return theme.copyWith(
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: scheme.onSurface.withValues(alpha: 0.07),
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: theme.brightness,
        primaryColor: scheme.primary,
        applyThemeToAll: true,
      ),
      appBarTheme: theme.appBarTheme.copyWith(
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: theme.textTheme.titleMedium?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 0.6,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: capsule.merge(theme.filledButtonTheme.style),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: capsule.merge(theme.outlinedButtonTheme.style),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: capsule.merge(theme.elevatedButtonTheme.style),
      ),
      textButtonTheme: TextButtonThemeData(
        style: capsule.merge(theme.textButtonTheme.style),
      ),
      floatingActionButtonTheme: theme.floatingActionButtonTheme.copyWith(
        shape: const StadiumBorder(),
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
      ),
      chipTheme: theme.chipTheme.copyWith(shape: const StadiumBorder()),
      popupMenuTheme: theme.popupMenuTheme.copyWith(
        color: scheme.surface,
        elevation: 12,
        shadowColor: Colors.black.withValues(alpha: 0.3),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      dialogTheme: theme.dialogTheme.copyWith(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
      snackBarTheme: theme.snackBarTheme.copyWith(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        backgroundColor: dark
            ? const Color(0xF23A3A3C)
            : const Color(0xEB1C1C1E),
        contentTextStyle: theme.textTheme.bodyMedium?.copyWith(
          fontSize: 15,
          letterSpacing: -0.2,
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: fill,
        border: field,
        enabledBorder: field,
        disabledBorder: field,
        focusedBorder: field,
        errorBorder: field.copyWith(
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: field.copyWith(
          borderSide: BorderSide(color: scheme.error),
        ),
        hintStyle: TextStyle(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
        ),
      ),
      listTileTheme: theme.listTileTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(fieldRadius),
        ),
      ),
    );
  }
}
