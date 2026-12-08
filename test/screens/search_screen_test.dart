import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yuikal/data/anime_repository.dart';
import 'package:yuikal/models/anime.dart';
import 'package:yuikal/screens/search_screen.dart';

import '../fakes.dart';

/// The real [AnimeRepository] turns unexpected errors into [AnimeException]s
/// itself, so to reach the screen's own safety net the test repository lets
/// them through.
class _LeakyRepository extends AnimeRepository {
  _LeakyRepository(this.onSearch) : super([FakeSource((_) => [])]);

  final Future<List<Anime>> Function(String query) onSearch;
  final queries = <String>[];

  @override
  Future<List<Anime>> search(String query) {
    queries.add(query);
    return onSearch(query);
  }
}

Widget _host(AnimeRepository repository) => MaterialApp(
      home: Scaffold(body: SearchScreen(repository: repository)),
    );

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(EditableText), text);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump();
}

void main() {
  testWidgets('an unexpected exception ends loading and shows a friendly error',
      (tester) async {
    final repository =
        _LeakyRepository((_) async => throw StateError('secret detail'));
    await tester.pumpWidget(_host(repository));

    await _type(tester, 'naruto');

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.textContaining('secret detail'), findsNothing);
    expect(find.textContaining('Bad state'), findsNothing);
  });

  testWidgets('an exception thrown before the first await is also handled',
      (tester) async {
    final repository = _LeakyRepository((_) => throw StateError('sync failure'));
    await tester.pumpWidget(_host(repository));

    await _type(tester, 'naruto');

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
  });

  testWidgets('Retry searches the same text again and shows the results',
      (tester) async {
    var calls = 0;
    final repository = _LeakyRepository((_) async {
      calls++;
      if (calls == 1) throw StateError('boom');
      return [anime(7, 'Naruto Found')];
    });
    await tester.pumpWidget(_host(repository));
    await _type(tester, 'naruto');
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(repository.queries, ['naruto', 'naruto']);
    expect(find.text('Naruto Found'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a failing Retry shows the error again instead of a spinner',
      (tester) async {
    final repository = _LeakyRepository((_) async => throw StateError('down'));
    await tester.pumpWidget(_host(repository));
    await _type(tester, 'naruto');

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(repository.queries.length, 2);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
  });

  testWidgets('a late failure from an older search does not replace newer results',
      (tester) async {
    final first = Completer<List<Anime>>();
    final repository = _LeakyRepository((query) {
      if (query == 'naru') return first.future;
      return Future.value([anime(8, 'Newer Result')]);
    });
    await tester.pumpWidget(_host(repository));

    await _type(tester, 'naru');
    await _type(tester, 'naruto');
    expect(find.text('Newer Result'), findsOneWidget);

    first.completeError(StateError('old request failed'));
    await tester.pump();

    expect(find.text('Newer Result'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('a failure that arrives after the screen is gone is ignored',
      (tester) async {
    final gate = Completer<List<Anime>>();
    final repository = _LeakyRepository((_) => gate.future);
    await tester.pumpWidget(_host(repository));
    await _type(tester, 'naruto');

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    gate.completeError(StateError('late failure'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
