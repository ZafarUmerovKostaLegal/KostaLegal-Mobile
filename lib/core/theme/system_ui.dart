import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppSystemUi {
  static const SystemUiOverlayStyle lightOverlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
  );

  static const SystemUiOverlayStyle darkOverlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarDividerColor: Colors.transparent,
  );

  static SystemUiOverlayStyle overlayFor(Brightness brightness) =>
      brightness == Brightness.dark ? darkOverlay : lightOverlay;

  static SystemUiOverlayStyle overlayForThemeMode(ThemeMode mode) {
    if (mode == ThemeMode.dark) return darkOverlay;
    if (mode == ThemeMode.light) return lightOverlay;
    return lightOverlay;
  }

  static Future<void> configure({ThemeMode mode = ThemeMode.light}) async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    apply(mode);
  }

  static void apply(ThemeMode mode) {
    SystemChrome.setSystemUIOverlayStyle(overlayForThemeMode(mode));
  }
}
