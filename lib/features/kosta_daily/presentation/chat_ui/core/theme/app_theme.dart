import 'package:flutter/material.dart';

import '../../../../../../core/platform/app_platform.dart';
import '../../../../../../core/theme/app_theme.dart' as core;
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
  static const Color brand = core.AppTheme.brand;

  static double get radius =>
      AppPlatform.isCupertino ? 20 : core.AppTheme.controlRadius;

  static ThemeData light([Color accent = brand]) =>
      _build(Brightness.light, accent);
  static ThemeData dark([Color accent = brand]) =>
      _build(Brightness.dark, accent);

  static ThemeData _build(Brightness brightness, Color accent) {
    final isDark = brightness == Brightness.dark;
    final base = core.AppTheme.accented(brightness, accent);
    final scheme = base.colorScheme;
    final page = base.scaffoldBackgroundColor;
    final fontFamily = core.AppTheme.fontFamily;

    final chat = isDark
        ? ChatColors(
            bubbleOut: Color.lerp(accent, Colors.white, 0.12)!,
            onBubbleOut: const Color(0xFFF2F5F8),
            metaOut: Color.lerp(accent, Colors.white, 0.6)!,
            bubbleIn: scheme.surfaceContainerHigh,
            onBubbleIn: scheme.onSurface,
            metaIn: scheme.onSurfaceVariant,
            bubbleBorder: scheme.outlineVariant,
            background: page,
            online: const Color(0xFF4FAE4E),
            band: page,
            selection: Color.lerp(accent, Colors.white, 0.15)!,
            onSelection: Colors.white,
          )
        : ChatColors(
            bubbleOut: Color.lerp(accent, Colors.white, 0.84)!,
            onBubbleOut: const Color(0xFF0F1B2A),
            metaOut: Color.lerp(accent, Colors.white, 0.25)!,
            bubbleIn: Colors.white,
            onBubbleIn: scheme.onSurface,
            metaIn: const Color(0xFF8A94A3),
            bubbleBorder: scheme.outlineVariant,
            background: page,
            online: const Color(0xFF2E9E6B),
            band: page,
            selection: accent,
            onSelection: Colors.white,
          );

    return core.AppTheme.adapt(
      base.copyWith(
        scaffoldBackgroundColor: scheme.surface,
        splashFactory: Adaptive.isApple ? NoSplash.splashFactory : null,
        textTheme: base.textTheme.copyWith(
          bodyMedium: TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            height: 1.4,
            color: scheme.onSurface,
          ),
        ),
        appBarTheme: base.appBarTheme.copyWith(
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          centerTitle: false,
          toolbarHeight: 60,
        ),
        listTileTheme: ListTileThemeData(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          minVerticalPadding: 10,
          horizontalTitleGap: 16,
          iconColor: scheme.onSurfaceVariant,
          titleTextStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: scheme.onSurface,
          ),
          subtitleTextStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 13,
            color: scheme.onSurfaceVariant,
          ),
        ),
        drawerTheme: DrawerThemeData(
          backgroundColor: scheme.surface,
          surfaceTintColor: Colors.transparent,
          shape: const RoundedRectangleBorder(),
          width: 300,
        ),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: scheme.surface,
          surfaceTintColor: Colors.transparent,
        ),
        tooltipTheme: const TooltipThemeData(
          waitDuration: Duration(milliseconds: 500),
        ),
        extensions: [chat],
      ),
    );
  }
}
