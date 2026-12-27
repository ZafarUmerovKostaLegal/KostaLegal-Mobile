import 'package:flutter/material.dart';

import '../../../../../../core/theme/cupertino_theme.dart';
import '../../../../../../core/platform/app_platform.dart';
import '../adaptive.dart';

@immutable
class ChatColors extends ThemeExtension<ChatColors> {
  const ChatColors({
    required this.bubbleOut,
    required this.onBubbleOut,
    required this.metaOut,
    required this.bubbleIn,
    required this.onBubbleIn,
    required this.metaIn,
    required this.bubbleBorder,
    required this.background,
    required this.online,
    required this.band,
    required this.selection,
    required this.onSelection,
  });

  final Color bubbleOut;
  final Color onBubbleOut;
  final Color metaOut;
  final Color bubbleIn;
  final Color onBubbleIn;
  final Color metaIn;
  final Color bubbleBorder;
  final Color background;
  final Color online;

  final Color band;

  final Color selection;
  final Color onSelection;

  static ChatColors of(BuildContext context) =>
      Theme.of(context).extension<ChatColors>()!;

  @override
  ChatColors copyWith() => this;

  @override
  ChatColors lerp(ThemeExtension<ChatColors>? other, double t) {
    if (other is! ChatColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return ChatColors(
      bubbleOut: l(bubbleOut, other.bubbleOut),
      onBubbleOut: l(onBubbleOut, other.onBubbleOut),
      metaOut: l(metaOut, other.metaOut),
      bubbleIn: l(bubbleIn, other.bubbleIn),
      onBubbleIn: l(onBubbleIn, other.onBubbleIn),
      metaIn: l(metaIn, other.metaIn),
      bubbleBorder: l(bubbleBorder, other.bubbleBorder),
      background: l(background, other.background),
      online: l(online, other.online),
      band: l(band, other.band),
      selection: l(selection, other.selection),
      onSelection: l(onSelection, other.onSelection),
    );
  }
}

abstract final class AppTheme {
  static const Color navy = Color(0xFF1F3A5F);

  static double get radius => AppPlatform.isCupertino ? 20 : 10;

  static ThemeData light([Color accent = navy]) =>
      _build(Brightness.light, accent);
  static ThemeData dark([Color accent = navy]) =>
      _build(Brightness.dark, accent);

  static ThemeData _build(Brightness brightness, Color accent) {
    final isDark = brightness == Brightness.dark;
    const darkSurface = Color(0xFF17212B);
    const darkBackground = Color(0xFF0E1621);

    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: brightness,
        ).copyWith(
          primary: isDark ? Color.lerp(accent, Colors.white, 0.5)! : accent,
          onPrimary: isDark ? const Color(0xFF0D1B2C) : Colors.white,
          surface: isDark ? darkSurface : Colors.white,
          onSurface: isDark ? const Color(0xFFE9EDF2) : const Color(0xFF141A22),
          onSurfaceVariant: isDark
              ? const Color(0xFF7F91A4)
              : const Color(0xFF6B7684),
          outlineVariant: isDark
              ? const Color(0xFF0F1923)
              : const Color(0xFFE4E7EB),
          surfaceContainerHighest: isDark
              ? const Color(0xFF242F3D)
              : const Color(0xFFF0F2F5),
        );

    final chat = isDark
        ? ChatColors(
            bubbleOut: Color.lerp(accent, Colors.white, 0.12)!,
            onBubbleOut: const Color(0xFFF2F5F8),
            metaOut: Color.lerp(accent, Colors.white, 0.6)!,
            bubbleIn: const Color(0xFF182533),
            onBubbleIn: const Color(0xFFE9EDF2),
            metaIn: const Color(0xFF7F91A4),
            bubbleBorder: const Color(0xFF182533),
            background: darkBackground,
            online: const Color(0xFF4FAE4E),
            band: darkBackground,
            selection: Color.lerp(accent, Colors.white, 0.15)!,
            onSelection: Colors.white,
          )
        : ChatColors(
            bubbleOut: Color.lerp(accent, Colors.white, 0.84)!,
            onBubbleOut: const Color(0xFF0F1B2A),
            metaOut: Color.lerp(accent, Colors.white, 0.25)!,
            bubbleIn: Colors.white,
            onBubbleIn: const Color(0xFF141A22),
            metaIn: const Color(0xFF8A94A3),
            bubbleBorder: const Color(0xFFE3E7ED),
            background: const Color(0xFFEFF2F5),
            online: const Color(0xFF2E9E6B),
            band: const Color(0xFFF0F2F5),
            selection: accent,
            onSelection: Colors.white,
          );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );

    final theme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      splashFactory: Adaptive.isApple ? NoSplash.splashFactory : null,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 60,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        minVerticalPadding: 10,
        horizontalTitleGap: 22,
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: TextStyle(fontSize: 16, color: scheme.onSurface),
        subtitleTextStyle: TextStyle(
          fontSize: 13.5,
          color: scheme.onSurfaceVariant,
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(),
        width: 300,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isDark ? const Color(0xFF1F2B38) : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shape: shape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: shape,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.primary,
        shape: const CircleBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: shape),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(shape)),
      ),
      tooltipTheme: const TooltipThemeData(
        waitDuration: Duration(milliseconds: 500),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: shape,
      ),
      extensions: [chat],
    );
    if (!AppPlatform.isCupertino) return theme;
    return CupertinoAppTheme.shape(theme);
  }
}
