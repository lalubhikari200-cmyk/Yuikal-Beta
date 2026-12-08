import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yuikal/data/anime_data_source.dart';
import 'package:yuikal/data/anime_exception.dart';
import 'package:yuikal/data/anime_repository.dart';
import 'package:yuikal/models/anime.dart';
import 'package:yuikal/screens/home_screen.dart';

import '../fakes.dart';

/// A source that also lists movies, so every Home section can load.
class _HomeSource extends FakeSource implements AnimeMovieSource {
  _HomeSource(super.answer);

  @override
  Future<List<Anime>> movies() async {
    calls.add('movies');
    return answer('movies');
  }
}

Widget _home(AnimeRepository repository) => MaterialApp(
      home: Scaffold(
        body: HomeScreen(repository: repository, onSearch: (_) {}),
      ),
    );

void _tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

List<Anime> _answer(String request) => switch (request) {
      'trending' => [anime(1, 'Trend One')],
      'ongoing' => [anime(2, 'Ongoing One')],
      'upcoming' => [anime(3, 'Soon One')],
      'movies' => [anime(4, 'Movie One')],
      'recentlyAired' => [anime(5, 'Fresh One')],
      _ => [],
    };

int _count(_HomeSource source, String request) =>
    source.calls.where((call) => call == request).length;

void main() {
  testWidgets('one failing section does not stop the others', (tester) async {
    _tallScreen(tester);
    final source = _HomeSource((request) =>
        request == 'ongoing' ? throw StateError('secret detail') : _answer(request));
    await tester.pumpWidget(_home(AnimeRepository([source])));
    await tester.pump();
    await tester.pump();

    expect(find.text('Trend One'), findsWidgets);
    expect(find.text('Soon One'), findsWidgets);
    expect(find.text('Movie One'), findsWidgets);
    expect(find.text('Fresh One'), findsWidgets);
    expect(find.text('Ongoing One'), findsNothing);
    expect(find.text('Something went wrong while loading.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('secret detail'), findsNothing);
  });

  testWidgets('Retry recovers the failed section without reloading the others',
      (tester) async {
    _tallScreen(tester);
    late final _HomeSource source;
    source = _HomeSource((request) {
      if (request == 'ongoing' && _count(source, 'ongoing') == 1) {
        throw const AnimeException(AnimeErrorKind.network, 'Could not connect.');
      }
      return _answer(request);
    });
    await tester.pumpWidget(_home(AnimeRepository([source])));
    await tester.pump();
    await tester.pump();
    expect(find.text('Could not connect.'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Ongoing One'), findsWidgets);
    expect(find.text('Try again'), findsNothing);
    expect(_count(source, 'ongoing'), 2);
    for (final request in ['trending', 'upcoming', 'movies', 'recentlyAired']) {
      expect(_count(source, request), 1, reason: request);
    }
  });

  testWidgets('an empty section offers Retry and recovers', (tester) async {
    _tallScreen(tester);
    var upcoming = <Anime>[];
    final source = _HomeSource(
      (request) => request == 'upcoming' ? upcoming : _answer(request),
    );
    await tester.pumpWidget(_home(AnimeRepository([source])));
    await tester.pump();
    await tester.pump();

    expect(find.text('Nothing to show right now.'), findsOneWidget);
    upcoming = [anime(3, 'Soon One')];
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Soon One'), findsWidgets);
    expect(find.text('Nothing to show right now.'), findsNothing);
  });

  testWidgets('results that arrive after Home is gone are ignored',
      (tester) async {
    _tallScreen(tester);
    final gate = Completer<List<Anime>>();
    final source = _HomeSource(
      (request) => request == 'trending' ? gate.future : _answer(request),
    );
    await tester.pumpWidget(_home(AnimeRepository([source])));
    await tester.pump();

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    gate.completeError(StateError('late failure'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
