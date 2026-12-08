import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yuikal/theme.dart';
import 'package:yuikal/widgets/bottom_nav.dart';

void usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Hosts [BottomNav] the way [MainShell] does: as the scaffold's
/// bottomNavigationBar, so layout space is reserved for it.
Widget host({
  required ThemeData theme,
  int selected = 0,
  ValueChanged<int>? onSelected,
  EdgeInsets viewInsets = EdgeInsets.zero,
}) {
  return MaterialApp(
    theme: theme,
    home: MediaQuery(
      data: MediaQueryData(viewInsets: viewInsets),
      child: Scaffold(
        body: const SizedBox.expand(key: ValueKey('page')),
        bottomNavigationBar: BottomNav(
          selected: selected,
          onSelected: onSelected ?? (_) {},
        ),
      ),
    ),
  );
}

Finder get pill => find.byKey(const ValueKey('bottom-nav-pill'));

Finder get navArea =>
    find.ancestor(of: pill, matching: find.byType(Padding)).first;

/// The single selected pill highlight inside the bar.
Finder get highlight => find.byWidgetPredicate(
      (widget) =>
          widget is AnimatedContainer &&
          widget.decoration is BoxDecoration &&
          (widget.decoration! as BoxDecoration).color != null &&
          (widget.decoration! as BoxDecoration).color != Colors.transparent,
    );

void main() {
  testWidgets('shows exactly the four tabs and reports taps', (tester) async {
    usePhone(tester);
    final taps = <int>[];
    await tester.pumpWidget(
      host(theme: buildDarkTheme(), selected: 0, onSelected: taps.add),
    );

    for (final label in ['Home', 'Search', 'Watchlist', 'Profile']) {
      expect(
        find.descendant(of: find.byType(BottomNav), matching: find.text(label)),
        findsOneWidget,
      );
    }

    await tester.tap(find.text('Watchlist'));
    await tester.tap(find.text('Profile'));
    expect(taps, [2, 3]);
  });

  testWidgets('floats as an inset rounded pill instead of a flat bar',
      (tester) async {
    usePhone(tester);
    await tester.pumpWidget(host(theme: buildDarkTheme()));

    final rect = tester.getRect(pill);
    // Comfortable inset from both screen edges.
    expect(rect.left, greaterThanOrEqualTo(12));
    expect(390 - rect.right, greaterThanOrEqualTo(12));
    expect(rect.width, lessThan(390));

    final decoration =
        tester.widget<DecoratedBox>(pill).decoration as BoxDecoration;
    final radius = decoration.borderRadius! as BorderRadius;
    expect(radius.topLeft.x, greaterThan(20));
    expect(decoration.boxShadow, isNotEmpty);
  });

  testWidgets('floats on a neutral shadow with no violet halo', (tester) async {
    usePhone(tester);

    for (final (theme, palette) in [
      (buildDarkTheme(), AppPalette.dark),
      (buildLightTheme(), AppPalette.light),
    ]) {
      await tester.pumpWidget(host(theme: theme));
      await tester.pumpAndSettle();

      final decoration =
          tester.widget<DecoratedBox>(pill).decoration as BoxDecoration;

      // Elevation exists, but every shadow is a neutral black: no brand tint
      // may bleed out around the pill as a purple background.
      expect(decoration.boxShadow, isNotEmpty);
      for (final shadow in decoration.boxShadow!) {
        final argb = shadow.color.toARGB32();
        expect((argb >> 16) & 0xFF, (argb >> 8) & 0xFF);
        expect((argb >> 8) & 0xFF, argb & 0xFF);
      }

      // The pill keeps its own surface, clearly separated from the page.
      expect(decoration.color, palette.navBackground);
      expect(decoration.color, isNot(theme.scaffoldBackgroundColor));
    }
  });

  testWidgets('never covers page content', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(host(theme: buildDarkTheme()));

    final page = tester.getRect(find.byKey(const ValueKey('page')));
    final bar = tester.getRect(pill);
    expect(page.bottom, lessThanOrEqualTo(bar.top));
  });

  testWidgets('highlights only the selected tab in both themes',
      (tester) async {
    usePhone(tester);

    for (final (theme, palette) in [
      (buildDarkTheme(), AppPalette.dark),
      (buildLightTheme(), AppPalette.light),
    ]) {
      await tester.pumpWidget(host(theme: theme, selected: 2));
      await tester.pumpAndSettle();

      expect(highlight, findsOneWidget);
      expect(
        (tester.widget<AnimatedContainer>(highlight).decoration! as BoxDecoration)
            .color,
        palette.navPill,
      );
      // Selected tab shows the filled icon in the brand colour.
      final icon = tester.widget<Icon>(find.byIcon(Icons.bookmark_rounded));
      expect(icon.color, palette.navActive);
      // Unselected tabs stay readable against the bar surface.
      final unselected = tester.widget<Icon>(find.byIcon(Icons.home_outlined));
      expect(unselected.color, palette.navInactive);
      expect(
        (tester.widget<Text>(find.text('Search')).style ??
                DefaultTextStyle.of(tester.element(find.text('Search'))).style)
            .color,
        palette.navInactive,
      );
    }
  });

  testWidgets('animated highlight transitions between tabs', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(host(theme: buildLightTheme(), selected: 0));
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);

    await tester.pumpWidget(host(theme: buildLightTheme(), selected: 1));
    // Mid-animation both states exist; after settling only Search is active.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.home_rounded), findsNothing);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(highlight, findsOneWidget);
  });

  testWidgets('slides away while the keyboard is open', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(host(theme: buildDarkTheme()));

    final idle = tester.widget<IgnorePointer>(
      find.descendant(
        of: find.byType(BottomNav),
        matching: find.byType(IgnorePointer),
      ).first,
    );
    expect(idle.ignoring, isFalse);

    await tester.pumpWidget(
      host(theme: buildDarkTheme(), viewInsets: const EdgeInsets.only(bottom: 320)),
    );
    await tester.pumpAndSettle();

    final hidden = tester.widget<IgnorePointer>(
      find.descendant(
        of: find.byType(BottomNav),
        matching: find.byType(IgnorePointer),
      ).first,
    );
    expect(hidden.ignoring, isTrue);
    final opacity = tester.widget<AnimatedOpacity>(
      find.descendant(
        of: find.byType(BottomNav),
        matching: find.byType(AnimatedOpacity),
      ).first,
    );
    expect(opacity.opacity, 0);
  });
}
