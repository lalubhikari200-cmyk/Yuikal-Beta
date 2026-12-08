import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yuikal/theme.dart';
import 'package:yuikal/theme_controller.dart';

void main() {
  test('light and dark themes expose their palettes', () {
    final light = buildLightTheme();
    final dark = buildDarkTheme();

    expect(light.extension<AppPalette>(), AppPalette.light);
    expect(dark.extension<AppPalette>(), AppPalette.dark);
    expect(light.scaffoldBackgroundColor, LightColors.background);
    expect(dark.scaffoldBackgroundColor, AppColors.background);

    // Brand accents stay consistent across both modes.
    expect(AppPalette.light.purple, AppPalette.dark.purple);
    expect(AppPalette.light.violet, AppPalette.dark.violet);

    // Light mode is a distinct, designed palette, not the dark one inverted.
    expect(AppPalette.light.text, isNot(AppPalette.dark.text));
    expect(AppPalette.light.card, isNot(AppPalette.dark.card));
  });

  testWidgets('context.palette follows the active theme', (tester) async {
    late AppPalette lightPalette;
    late AppPalette darkPalette;

    Widget probe(ThemeData theme, void Function(AppPalette) sink) {
      return MaterialApp(
        theme: theme,
        home: Builder(
          builder: (context) {
            sink(context.palette);
            return const SizedBox.shrink();
          },
        ),
      );
    }

    await tester.pumpWidget(probe(buildLightTheme(), (p) => lightPalette = p));
    await tester.pumpAndSettle();
    await tester.pumpWidget(probe(buildDarkTheme(), (p) => darkPalette = p));
    await tester.pumpAndSettle();

    expect(lightPalette.text, LightColors.text);
    expect(darkPalette.text, AppColors.text);
    expect(lightPalette.background, LightColors.background);
    expect(darkPalette.background, AppColors.background);
  });

  test('theme controller persists and restores the selected mode', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = ThemeController(prefs: prefs);

    await controller.load();
    expect(controller.mode, ThemeMode.system);

    await controller.setMode(ThemeMode.light);
    expect(controller.mode, ThemeMode.light);
    expect(prefs.getString('theme_mode'), 'light');

    final restored = ThemeController(prefs: prefs);
    await restored.load();
    expect(restored.mode, ThemeMode.light);
  });
}
