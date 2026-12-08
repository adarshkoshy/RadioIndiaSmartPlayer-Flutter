import 'package:flutter/material.dart';

/// Studio theme (port of `ui/Theme.kt`): warm studio palette — cream canvas
/// `#FAF7F2` with a burnt-amber primary `#A14203` in light mode, near-black
/// `#100E0C` with an amber primary `#F59E0B` in night mode.
class StudioTheme {
  static const canvasLight = Color(0xFFFAF7F2);
  static const canvasDark = Color(0xFF100E0C);
  static const primaryLight = Color(0xFFA14203);
  static const primaryDark = Color(0xFFF59E0B);
  static const onPrimaryLight = Color(0xFFFFFFFF);
  static const onPrimaryDark = Color(0xFF1F1300);
  static const surfaceLight = Color(0xFFFFFFFF);
  static const surfaceDark = Color(0xFF1A1714);
  static const surfaceContainerLight = Color(0xFFF2EDE6);
  static const surfaceContainerDark = Color(0xFF221E1A);
  static const outlineLight = Color(0xFFD8CFC3);
  static const outlineDark = Color(0xFF3A342E);

  static ThemeData light() => _build(
        brightness: Brightness.light,
        canvas: canvasLight,
        primary: primaryLight,
        onPrimary: onPrimaryLight,
        surface: surfaceLight,
        surfaceContainer: surfaceContainerLight,
        outline: outlineLight,
      );

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        canvas: canvasDark,
        primary: primaryDark,
        onPrimary: onPrimaryDark,
        surface: surfaceDark,
        surfaceContainer: surfaceContainerDark,
        outline: outlineDark,
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color canvas,
    required Color primary,
    required Color onPrimary,
    required Color surface,
    required Color surfaceContainer,
    required Color outline,
  }) =>
      ThemeData(
        useMaterial3: true,
        brightness: brightness,
        scaffoldBackgroundColor: canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          brightness: brightness,
          primary: primary,
          onPrimary: onPrimary,
          surface: surface,
          outline: outline,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: canvas,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: surfaceContainer,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: outline.withValues(alpha: 0.4)),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: surface,
          indicatorColor: primary.withValues(alpha: 0.16),
        ),
        sliderTheme: const SliderThemeData(
          showValueIndicator: ShowValueIndicator.always,
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          },
        ),
      );
}
