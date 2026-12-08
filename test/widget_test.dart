import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yuikal/data/anime_exception.dart';
import 'package:yuikal/data/anime_repository.dart';
import 'package:yuikal/main.dart';
import 'package:yuikal/screens/search_screen.dart';
import 'package:yuikal/widgets/bottom_nav.dart';

import 'fakes.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Finder navItem(String label) =>
    find.descendant(of: find.byType(BottomNav), matching: find.text(label));

Finder get searchBox => find.descendant(
      of: find.byType(SearchScreen),
      matching: find.byType(EditableText),
    );

void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('Home loads; Search debounces and shows empty state', (tester) async {
    usePhoneScreen(tester);
    final source = FakeSource((request) => switch (request) {
          'search:zzzz' => [],
          _ when request.startsWith('search:') => [anime(9, 'Found Show')],
          _ => [anime(1, 'Home Show')],
        });
    await tester.pumpWidget(YuikalApp(repository: AnimeRepository([source])));
    await settle(tester);
    expect(find.text('Home Show'), findsWidgets);

    await tester.tap(navItem('Search'));
    await settle(tester);
    await tester.enterText(searchBox, 'na');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(searchBox, 'naru');
    await tester.pump(const Duration(milliseconds: 600));
    await settle(tester);
    expect(source.calls.where((c) => c.startsWith('search:')), ['search:naru']);
    expect(find.text('Found Show'), findsOneWidget);

    await tester.enterText(searchBox, 'zzzz');
    await tester.pump(const Duration(milliseconds: 600));
    await settle(tester);
    expect(find.text('No anime found for "zzzz".'), findsOneWidget);

    await tester.tap(navItem('Profile'));
    await settle(tester);
    expect(
      find.text('Sign in is unavailable without backend keys.'),
      findsOneWidget,
    );
  });

  testWidgets('switching tabs keeps each page state alive', (tester) async {
    usePhoneScreen(tester);
    final source = FakeSource((request) => switch (request) {
          _ when request.startsWith('search:') => [anime(9, 'Found Show')],
          _ => [anime(1, 'Home Show')],
        });
    await tester.pumpWidget(YuikalApp(repository: AnimeRepository([source])));
    await settle(tester);

    await tester.tap(navItem('Search'));
    await settle(tester);
    await tester.enterText(searchBox, 'naru');
    await tester.pump(const Duration(milliseconds: 600));
    await settle(tester);

    await tester.tap(navItem('Home'));
    await settle(tester);
    await tester.tap(navItem('Search'));
    await settle(tester);

    // Both the entered query and its results survive the round trip.
    expect(find.text('naru'), findsOneWidget);
    expect(find.text('Found Show'), findsOneWidget);
  });

  testWidgets('shows an error and recovers with "Try again"', (tester) async {
    usePhoneScreen(tester);
    var online = false;
    final source = FakeSource((_) => online
        ? [anime(1, 'Home Show')]
        : throw const AnimeException(AnimeErrorKind.network, 'offline'));
    await tester.pumpWidget(YuikalApp(repository: AnimeRepository([source])));
    await settle(tester);
    expect(find.text('Try again'), findsNWidgets(5));

    online = true;
    await tester.tap(find.text('Try again').first);
    await settle(tester);
    expect(find.text('Try again'), findsNWidgets(4));
  });
}
