import 'package:material_ui/material_ui.dart';

/// All app colours live here, so the look can be changed in one place.
///
/// [AppColors] holds the **dark** theme colours (the original look).  [LightColors]
/// holds the corresponding **light** theme colours.  Brand accents (purple,
/// violet, lavender) are shared across both so YUIKAL's identity stays consistent.
abstract final class AppColors {
  static const background = Color(0xFF08060D);
  static const surface = Color(0xFF151022);
  static const card = Color(0xFF120E1E);
  static const cardBorder = Color(0xFF241C38);
  static const border = Color(0xFF2B2240);
  static const bannerBorder = Color(0xFF3A2A63);
  static const navBackground = Color(0xFF100C1A);
  static const navPill = Color(0xFF35206B);
  static const purple = Color(0xFF7C3AED);
  static const violet = Color(0xFF9B6DFF);
  static const link = Color(0xFFB9A2FF);
  static const upcoming = Color(0xFFC4A8FF);
  static const lavender = Color(0xFFD5C7FF);
  static const text = Color(0xFFF4F0FF);
  static const mutedText = Color(0xFFA79FC0);
  static const navInactive = Color(0xFF928AAB);
}

/// Light theme colours.  Brand accents are identical to [AppColors] so the
/// violet/purple identity is preserved across both themes.
abstract final class LightColors {
  static const background = Color(0xFFFFFBFF);
  static const surface = Color(0xFFFFFFFF);
  static const card = Color(0xFFFFFFFF);
  static const cardBorder = Color(0xFFE2D5F1);
  static const border = Color(0xFFC4B5E1);
  static const bannerBorder = Color(0xFFB8A8E8);
  static const navBackground = Color(0xFFF5F3FB);
  static const navPill = Color(0xFFE8D8F5);
  static const purple = Color(0xFF7C3AED);
  static const violet = Color(0xFF9B6DFF);
  static const link = Color(0xFF7C3AED);
  static const upcoming = Color(0xFFC4A8FF);
  static const lavender = Color(0xFFD5C7FF);
  static const text = Color(0xFF1A1A2E);
  static const mutedText = Color(0xFF6B5BAC);
  static const navInactive = Color(0xFFA89AB5);
}

/// Returns [ThemeData] for the dark theme (the app's original look).
ThemeData buildDarkTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    fontFamily: 'Outfit',
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.purple,
      brightness: Brightness.dark,
      surface: AppColors.background,
      onSurface: AppColors.text,
    ),
  );
}

/// Returns [ThemeData] for the light theme.  Shares the same violet/purple
/// brand accents so YUIKAL looks consistent regardless of mode.
ThemeData buildLightTheme() {
  return ThemeData(
    brightness: Brightness.light,
    fontFamily: 'Outfit',
    scaffoldBackgroundColor: LightColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: LightColors.purple,
      brightness: Brightness.light,
      surface: LightColors.surface,
      onSurface: LightColors.text,
    ),
    cardColor: LightColors.card,
  );
}

/// Backward-compatible alias used by existing code and tests.
ThemeData buildAppTheme() => buildDarkTheme();