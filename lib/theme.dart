import 'package:material_ui/material_ui.dart';

/// Brand accents shared by both themes so YUIKAL's violet identity is stable.
abstract final class BrandColors {
  static const purple = Color(0xFF7C3AED);
  static const violet = Color(0xFF9B6DFF);
}

/// The app's original dark palette. Kept for backwards compatibility and as the
/// source values for the dark [AppPalette]. Widgets should read colours from
/// `context.palette` instead of using these directly, so light mode works.
abstract final class AppColors {
  static const background = Color(0xFF08060D);
  static const surface = Color(0xFF151022);
  static const card = Color(0xFF120E1E);
  static const cardBorder = Color(0xFF241C38);
  static const border = Color(0xFF2B2240);
  static const bannerBorder = Color(0xFF3A2A63);
  static const navBackground = Color(0xFF17122A);
  static const navPill = Color(0xFF35206B);
  static const purple = BrandColors.purple;
  static const violet = BrandColors.violet;
  static const link = Color(0xFFB9A2FF);
  static const upcoming = Color(0xFFC4A8FF);
  static const lavender = Color(0xFFD5C7FF);
  static const text = Color(0xFFF4F0FF);
  static const mutedText = Color(0xFFA79FC0);
  static const navInactive = Color(0xFF928AAB);
  static const navActive = Color(0xFFE6DDFF);
  static const dotInactive = Color(0xFF3A3050);
  static const shadow = Color(0x66000000);
  static const errorSurface = Color(0xFF2D1220);
  static const errorBorder = Color(0xFF7A2840);
  static const errorText = Color(0xFFFFB4C4);
  static const infoSurface = Color(0xFF1F1638);
  static const infoBorder = Color(0xFF3A2A63);
  static const infoText = Color(0xFFD5C7FF);
}

/// Light palette: a premium lavender/off-white dashboard rather than plain
/// white. Violet/purple accents stay identical to the dark theme.
abstract final class LightColors {
  static const background = Color(0xFFF6F4FC);
  static const surface = Color(0xFFFFFFFF);
  static const card = Color(0xFFFFFFFF);
  static const cardBorder = Color(0xFFEDE3F8);
  static const border = Color(0xFFE3D7F2);
  static const bannerBorder = Color(0xFFD9CBF3);
  static const navBackground = Color(0xFFFFFFFF);
  static const navPill = Color(0xFFEDE4FB);
  static const purple = BrandColors.purple;
  static const violet = BrandColors.violet;
  static const link = Color(0xFF6D28D9);
  static const upcoming = Color(0xFF8B5CF6);
  static const lavender = Color(0xFF4A3F63);
  static const text = Color(0xFF241E38);
  static const mutedText = Color(0xFF6B6478);
  static const navInactive = Color(0xFF9A93A8);
  static const navActive = Color(0xFF6D28D9);
  static const dotInactive = Color(0xFFD9CBF3);
  static const shadow = Color(0x140F0A1E);
  static const errorSurface = Color(0xFFFDECEF);
  static const errorBorder = Color(0xFFF3B8C4);
  static const errorText = Color(0xFFB4233B);
  static const infoSurface = Color(0xFFF1EAFE);
  static const infoBorder = Color(0xFFD6C2F7);
  static const infoText = Color(0xFF5B21B6);
}

/// Colours resolved for the active theme. Every widget reads this through
/// `context.palette`, so switching Light/Dark updates cards, text, inputs and
/// navigation at once without hardcoded black/white values.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.card,
    required this.cardBorder,
    required this.border,
    required this.bannerBorder,
    required this.navBackground,
    required this.navPill,
    required this.purple,
    required this.violet,
    required this.link,
    required this.upcoming,
    required this.lavender,
    required this.text,
    required this.mutedText,
    required this.navInactive,
    required this.navActive,
    required this.dotInactive,
    required this.shadow,
    required this.errorSurface,
    required this.errorBorder,
    required this.errorText,
    required this.infoSurface,
    required this.infoBorder,
    required this.infoText,
  });

  final Color background;
  final Color surface;
  final Color card;
  final Color cardBorder;
  final Color border;
  final Color bannerBorder;
  final Color navBackground;
  final Color navPill;
  final Color purple;
  final Color violet;
  final Color link;
  final Color upcoming;
  final Color lavender;
  final Color text;
  final Color mutedText;
  final Color navInactive;
  final Color navActive;
  final Color dotInactive;
  final Color shadow;
  final Color errorSurface;
  final Color errorBorder;
  final Color errorText;
  final Color infoSurface;
  final Color infoBorder;
  final Color infoText;

  /// Soft elevation used by cards and surfaces.
  List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: shadow,
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ];

  /// Neutral elevation for the floating navigation bar.
  ///
  /// Deliberately colourless: the bar lifts off the page with a soft black
  /// shadow only, so it never paints a tinted (violet) halo around itself. The
  /// opacity still follows the active theme's shadow strength.
  List<BoxShadow> get navShadow {
    final neutral = const Color(0xFF000000).withValues(alpha: shadow.a);
    return [
      BoxShadow(
        color: neutral,
        blurRadius: 22,
        offset: const Offset(0, 10),
        spreadRadius: -4,
      ),
      BoxShadow(
        color: neutral,
        blurRadius: 3,
        offset: const Offset(0, 1),
      ),
    ];
  }

  static const dark = AppPalette(
    background: AppColors.background,
    surface: AppColors.surface,
    card: AppColors.card,
    cardBorder: AppColors.cardBorder,
    border: AppColors.border,
    bannerBorder: AppColors.bannerBorder,
    navBackground: AppColors.navBackground,
    navPill: AppColors.navPill,
    purple: AppColors.purple,
    violet: AppColors.violet,
    link: AppColors.link,
    upcoming: AppColors.upcoming,
    lavender: AppColors.lavender,
    text: AppColors.text,
    mutedText: AppColors.mutedText,
    navInactive: AppColors.navInactive,
    navActive: AppColors.navActive,
    dotInactive: AppColors.dotInactive,
    shadow: AppColors.shadow,
    errorSurface: AppColors.errorSurface,
    errorBorder: AppColors.errorBorder,
    errorText: AppColors.errorText,
    infoSurface: AppColors.infoSurface,
    infoBorder: AppColors.infoBorder,
    infoText: AppColors.infoText,
  );

  static const light = AppPalette(
    background: LightColors.background,
    surface: LightColors.surface,
    card: LightColors.card,
    cardBorder: LightColors.cardBorder,
    border: LightColors.border,
    bannerBorder: LightColors.bannerBorder,
    navBackground: LightColors.navBackground,
    navPill: LightColors.navPill,
    purple: LightColors.purple,
    violet: LightColors.violet,
    link: LightColors.link,
    upcoming: LightColors.upcoming,
    lavender: LightColors.lavender,
    text: LightColors.text,
    mutedText: LightColors.mutedText,
    navInactive: LightColors.navInactive,
    navActive: LightColors.navActive,
    dotInactive: LightColors.dotInactive,
    shadow: LightColors.shadow,
    errorSurface: LightColors.errorSurface,
    errorBorder: LightColors.errorBorder,
    errorText: LightColors.errorText,
    infoSurface: LightColors.infoSurface,
    infoBorder: LightColors.infoBorder,
    infoText: LightColors.infoText,
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? card,
    Color? cardBorder,
    Color? border,
    Color? bannerBorder,
    Color? navBackground,
    Color? navPill,
    Color? purple,
    Color? violet,
    Color? link,
    Color? upcoming,
    Color? lavender,
    Color? text,
    Color? mutedText,
    Color? navInactive,
    Color? navActive,
    Color? dotInactive,
    Color? shadow,
    Color? errorSurface,
    Color? errorBorder,
    Color? errorText,
    Color? infoSurface,
    Color? infoBorder,
    Color? infoText,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      card: card ?? this.card,
      cardBorder: cardBorder ?? this.cardBorder,
      border: border ?? this.border,
      bannerBorder: bannerBorder ?? this.bannerBorder,
      navBackground: navBackground ?? this.navBackground,
      navPill: navPill ?? this.navPill,
      purple: purple ?? this.purple,
      violet: violet ?? this.violet,
      link: link ?? this.link,
      upcoming: upcoming ?? this.upcoming,
      lavender: lavender ?? this.lavender,
      text: text ?? this.text,
      mutedText: mutedText ?? this.mutedText,
      navInactive: navInactive ?? this.navInactive,
      navActive: navActive ?? this.navActive,
      dotInactive: dotInactive ?? this.dotInactive,
      shadow: shadow ?? this.shadow,
      errorSurface: errorSurface ?? this.errorSurface,
      errorBorder: errorBorder ?? this.errorBorder,
      errorText: errorText ?? this.errorText,
      infoSurface: infoSurface ?? this.infoSurface,
      infoBorder: infoBorder ?? this.infoBorder,
      infoText: infoText ?? this.infoText,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: c(background, other.background),
      surface: c(surface, other.surface),
      card: c(card, other.card),
      cardBorder: c(cardBorder, other.cardBorder),
      border: c(border, other.border),
      bannerBorder: c(bannerBorder, other.bannerBorder),
      navBackground: c(navBackground, other.navBackground),
      navPill: c(navPill, other.navPill),
      purple: c(purple, other.purple),
      violet: c(violet, other.violet),
      link: c(link, other.link),
      upcoming: c(upcoming, other.upcoming),
      lavender: c(lavender, other.lavender),
      text: c(text, other.text),
      mutedText: c(mutedText, other.mutedText),
      navInactive: c(navInactive, other.navInactive),
      navActive: c(navActive, other.navActive),
      dotInactive: c(dotInactive, other.dotInactive),
      shadow: c(shadow, other.shadow),
      errorSurface: c(errorSurface, other.errorSurface),
      errorBorder: c(errorBorder, other.errorBorder),
      errorText: c(errorText, other.errorText),
      infoSurface: c(infoSurface, other.infoSurface),
      infoBorder: c(infoBorder, other.infoBorder),
      infoText: c(infoText, other.infoText),
    );
  }
}

/// `context.palette` returns the active [AppPalette].
extension AppPaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;
}

ThemeData _baseTheme(Brightness brightness, AppPalette palette) {
  final base = ThemeData(brightness: brightness, fontFamily: 'Outfit');
  return base.copyWith(
    scaffoldBackgroundColor: palette.background,
    colorScheme: base.colorScheme.copyWith(
      primary: palette.purple,
      onPrimary: Colors.white,
      secondary: palette.violet,
      surface: palette.surface,
      onSurface: palette.text,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: palette.text,
      displayColor: palette.text,
    ),
    primaryTextTheme: base.primaryTextTheme.apply(
      bodyColor: palette.text,
      displayColor: palette.text,
    ),
    iconTheme: IconThemeData(color: palette.mutedText),
    dividerColor: palette.border,
    cardColor: palette.card,
    canvasColor: palette.background,
    shadowColor: palette.shadow,
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: palette.violet,
      selectionColor: palette.violet.withValues(alpha: 0.3),
      selectionHandleColor: palette.violet,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: brightness == Brightness.dark
          ? palette.surface
          : palette.text,
      contentTextStyle: TextStyle(
        color: brightness == Brightness.dark ? palette.text : palette.surface,
        fontFamily: 'Outfit',
      ),
    ),
    extensions: [palette],
  );
}

/// Returns [ThemeData] for the dark theme (the app's original look).
ThemeData buildDarkTheme() => _baseTheme(Brightness.dark, AppPalette.dark);

/// Returns [ThemeData] for the light theme — a deliberately designed premium
/// lavender dashboard that shares the same violet/purple brand accents.
ThemeData buildLightTheme() => _baseTheme(Brightness.light, AppPalette.light);

/// Backward-compatible alias used by existing code and tests.
ThemeData buildAppTheme() => buildDarkTheme();
