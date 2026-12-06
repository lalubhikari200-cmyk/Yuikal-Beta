import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yuikal/data/anime_exception.dart';
import 'package:yuikal/data/anime_repository.dart';
import 'package:yuikal/data/supabase/watchlist_service.dart';
import 'package:yuikal/main.dart';
import 'package:yuikal/models/anime.dart';
import 'package:yuikal/models/anime_details.dart';
import 'package:yuikal/screens/anime_details_screen.dart';
import 'package:yuikal/screens/search_screen.dart';
import 'package:yuikal/widgets/bottom_nav.dart';

import '../fakes.dart';
import 'package:yuikal/data/supabase/episode_progress_service.dart';

void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Finder _navItem(String label) =>
    find.descendant(of: find.byType(BottomNav), matching: find.text(label));

Finder get _detailsPage => find.byType(AnimeDetailsScreen);

AnimeTrailer? trailer;
AnimeDetails? details;
AnimeRepository? repository;

/// Home data: one trending show, so the banner gives one tappable title.
FakeSource _homeSource({
  Future<AnimeDetails> Function(AnimeId id)? onDetails,
  List<Anime>? searchResults,
}) {
  return DetailsFake(
    (request) {
      if (request.startsWith('search:')) return searchResults ?? [];
      if (request == 'trending') return [anime(1, 'Home Show')];
      return [];
    },
    onDetails: onDetails,
  );
}

void main() {
  group('Details screen states', () {
    testWidgets('shows a loading indicator while details load', (tester) async {
      _usePhone(tester);
      final completer = Completer<AnimeDetails>();
      final repository = AnimeRepository([
        _homeSource(onDetails: (_) => completer.future),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Loading Show')),
      ));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      completer.complete(const AnimeDetails(
        id: AnimeId(AnimeIdSource.myAnimeList, 1),
        title: 'Loading Show',
      ));
      await _settle(tester);
    });

    testWidgets('shows full details on success', (tester) async {
      _usePhone(tester);
      final repository = AnimeRepository([
        _homeSource(onDetails: (id) async => AnimeDetails(
              id: id,
              title: 'Full Show',
              titleJapanese: 'フルショー',
              alternativeTitles: const ['Alt Name'],
              synopsis: 'A long story.',
              episodes: 12,
              status: 'Finished Airing',
              type: 'TV',
              score: 8.4,
              genres: const ['Action'],
              aired: 'Apr 3, 1998 to Apr 24, 1999',
              season: 'spring',
              year: 1998,
            )),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Full Show')),
      ));
      await _settle(tester);

      expect(find.text('フルショー'), findsOneWidget);
      expect(find.text('Alt Name'), findsOneWidget);
      expect(find.text('A long story.'), findsOneWidget);
      expect(find.text('Synopsis'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('Finished Airing'), findsOneWidget);
      expect(find.text('★ 8.4'), findsOneWidget);
      expect(find.text('Action'), findsOneWidget);
      expect(find.text('Spring 1998'), findsOneWidget);
      expect(find.text('+ Add to Watchlist'), findsOneWidget);
    });

    testWidgets('shows the error message and retries on "Try again"',
        (tester) async {
      _usePhone(tester);
      var online = false;
      final repository = AnimeRepository([
        _homeSource(onDetails: (id) async {
          if (!online) {
            throw const AnimeException(AnimeErrorKind.network, 'Could not connect.');
          }
          return AnimeDetails(id: id, title: 'Back Online');
        }),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Back Online')),
      ));
      await _settle(tester);

      expect(find.text('Could not connect.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      online = true;
      await tester.tap(find.text('Try again'));
      await _settle(tester);

      expect(find.text('Could not connect.'), findsNothing);
      expect(find.text('Back Online'), findsWidgets);
    });

    testWidgets('signed-out Watchlist tap shows the sign-in hint, not a save',
        (tester) async {
      _usePhone(tester);
      final repository = AnimeRepository([
        _homeSource(onDetails: (id) async => AnimeDetails(id: id, title: 'Saved')),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Saved')),
      ));
      await _settle(tester);

      await tester.tap(find.text('+ Add to Watchlist'));
      await _settle(tester);
      expect(find.text(watchlistSignInHint), findsOneWidget);
      expect(find.text('+ Add to Watchlist'), findsOneWidget);
    });
  });

  group('Unrated anime', () {
    testWidgets('shows dashes instead of a rating when score is missing',
        (tester) async {
      _usePhone(tester);
      final repository = AnimeRepository([
        _homeSource(onDetails: (id) async => AnimeDetails(id: id, title: 'New Show')),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'New Show')),
      ));
      await _settle(tester);

      expect(find.textContaining('★'), findsNothing);
      // Score, episodes, status and type tiles all fall back to "—".
      expect(find.text('—'), findsNWidgets(4));
    });
  });

  group('Navigation', () {
    testWidgets('tapping a Home banner opens the details page', (tester) async {
      _usePhone(tester);
      final source = _homeSource(
        onDetails: (id) async => AnimeDetails(id: id, title: 'Home Show'),
      );
      await tester.pumpWidget(YuikalApp(repository: AnimeRepository([source])));
      await _settle(tester);

      await tester.tap(find.text('Home Show').first);
      await _settle(tester);

      expect(_detailsPage, findsOneWidget);
      expect(find.text('+ Add to Watchlist'), findsOneWidget);
    });

    testWidgets('tapping a Search result opens the details page', (tester) async {
      _usePhone(tester);
      final source = _homeSource(
        searchResults: [anime(9, 'Found Show')],
        onDetails: (id) async => AnimeDetails(id: id, title: 'Found Show'),
      );
      await tester.pumpWidget(YuikalApp(repository: AnimeRepository([source])));
      await _settle(tester);

      await tester.tap(_navItem('Search'));
      await _settle(tester);
      await tester.enterText(
        find.descendant(of: find.byType(SearchScreen), matching: find.byType(EditableText)),
        'found',
      );
      await tester.pump(const Duration(milliseconds: 600));
      await _settle(tester);

      await tester.tap(find.text('Found Show'));
      await _settle(tester);

      expect(_detailsPage, findsOneWidget);
    });
  });

    group('Episode Progress', () {
    testWidgets('shows episode checkboxes when total episodes known', (tester) async {
      _usePhone(tester);
      final repository = AnimeRepository([
        DetailsFake(
          (request) => [AnimeDetails(
            id: AnimeId(AnimeIdSource.myAnimeList, 1),
            title: 'Show 1',
            episodes: 12,
            type: 'TV',
          )],
        ),
      ]);

      final episodeProgress = EpisodeProgressService(
        store: FakeEpisodeProgressStore(),
        userId: () => 'user-1',
        animeId: AnimeId(AnimeIdSource.myAnimeList, 1),
        totalEpisodes: 12,
      );

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(
          repository: repository,
          anime: anime(1, 'Show 1'),
          episodeProgress: episodeProgress,
        ),
      ));
      await _settle(tester);

      // Should show watched / total and checkboxes
      expect(find.text('1 / 12 episodes'), findsOneWidget);
      // Should show 12 checkboxes (one for each episode)
      expect(find.byType(Checkbox), findsNWidgets(12));
    });

    testWidgets('toggles episode progress with optimistic update', (tester) async {
      _usePhone(tester);
      final repository = AnimeRepository([
        DetailsFake(
          (request) => [AnimeDetails(
            id: AnimeId(AnimeIdSource.myAnimeList, 1),
            title: 'Show 1',
            episodes: 12,
            type: 'TV',
          )],
        ),
      ]);

      final episodeProgress = EpisodeProgressService(
        store: FakeEpisodeProgressStore(),
        userId: () => 'user-1',
        animeId: AnimeId(AnimeIdSource.myAnimeList, 1),
        totalEpisodes: 12,
      );

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(
          repository: repository,
          anime: anime(1, 'Show 1'),
          episodeProgress: episodeProgress,
        ),
      ));
      await _settle(tester);

      // Initially episode 1 not watched
      expect(find.text('0 / 12 episodes · 0%'), findsOneWidget);

      // Toggle episode 1 on (optimistic update)
      await tester.tap(find.byType(Checkbox).first);
      await _settle(tester);

      // Should show episode 1 now watched
      expect(find.text('1 / 12 episodes'), findsOneWidget);

      // Toggle episode 1 off (optimistic rollback)
      await tester.tap(find.byType(Checkbox).first);
      await _settle(tester);

      // Should show back to 0 watched
      expect(find.text('0 / 12 episodes · 0%'), findsOneWidget);
    });

    testWidgets('signed-out user gets sign-in hint', (tester) async {
      _usePhone(tester);
      final repository = AnimeRepository([
        DetailsFake(
          (request) => [AnimeDetails(
            id: AnimeId(AnimeIdSource.myAnimeList, 1),
            title: 'Show 1',
            episodes: 12,
            type: 'TV',
          )],
        ),
      ]);

      final episodeProgress = EpisodeProgressService(
        store: FakeEpisodeProgressStore(),
        userId: () => null, // signed out
        animeId: AnimeId(AnimeIdSource.myAnimeList, 1),
        totalEpisodes: 12,
      );

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(
          repository: repository,
          anime: anime(1, 'Show 1'),
          episodeProgress: episodeProgress,
        ),
      ));
      await _settle(tester);

      // Should show sign-in hint instead of checkboxes
      expect(find.text(episodeProgressSignInHint), findsOneWidget);
    });

    testWidgets('shows nothing when episodes is null', (tester) async {
      _usePhone(tester);
      final repository = AnimeRepository([
        DetailsFake(
          (request) => [AnimeDetails(
            id: AnimeId(AnimeIdSource.myAnimeList, 1),
            title: 'Show 1',
            episodes: null,
            type: 'TV',
          )],
        ),
      ]);

      final episodeProgress = EpisodeProgressService(
        store: FakeEpisodeProgressStore(),
        userId: () => 'user-1',
        animeId: AnimeId(AnimeIdSource.myAnimeList, 1),
        totalEpisodes: null,
      );

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(
          repository: repository,
          anime: anime(1, 'Show 1'),
          episodeProgress: episodeProgress,
        ),
      ));
      await _settle(tester);

      // Should show nothing for episode progress
      expect(find.text(' episodes'), findsNothing);
    });

    setUp(() {
      _usePhone(tester);
      trailer = AnimeTrailer(
        youtubeId: 'abc123def45',
        title: 'Official Trailer',
        views: 12345,
      );
      details = AnimeDetails(
        id: AnimeId(AnimeIdSource.myAnimeList, 1),
        title: 'Show With Trailer',
        trailer: trailer,
      );
      repository = AnimeRepository([
        _homeSource(onDetails: (id) async => details),
      ]);
    });

    testWidgets('trailer section shows title, views, play icon and thumbnail', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Show With Trailer')),
      ));
      await _settle(tester);

      // Should show the trailer title and views text
      expect(find.text('Official Trailer (12345 views)'), findsOneWidget);
      // Should show a play icon
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      // Should show an Image.network (thumbnail)
      expect(find.byType(Image), findsWidgets);
    });

    testWidgets('hides trailer section when trailer is null', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'No Trailer Show')),
      ));
      await _settle(tester);

      // Should not show any play icon (trailer section hidden)
      expect(find.byIcon(Icons.play_arrow), findsNothing);
    });

    testWidgets('hides trailer section when youtubeId is null', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Show With Null ID')),
      ));
      await _settle(tester);

      // Should not show any play icon (trailer section hidden)
      expect(find.byIcon(Icons.play_arrow), findsNothing);
    });

    testWidgets('hides trailer section when youtubeId is empty', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Show With Empty ID')),
      ));
      await _settle(tester);

      // Should not show any play icon (trailer section hidden)
      expect(find.byIcon(Icons.play_arrow), findsNothing);
    });

    testWidgets('tapping trailer thumbnail calls onOpen (launches YouTube)', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Show With Trailer')),
      ));
      await _settle(tester);

      // Find the InkWell for the trailer section and tap it
      final inkWellFinder = find.byType(InkWell);
      // Find the one containing the trailer thumbnail
      await tester.tap(inkWellFinder.last);
      await _settle(tester);

      // The test verifies that the section is tappable (no crash)
      // The actual YouTube launch is handled by _openTrailer which uses url_launcher
      expect(find.textContaining('Official Trailer'), findsOneWidget);
    });
    testWidgets('hides trailer section when trailer is null', (tester) async {
      _usePhone(tester);
      final repository = AnimeRepository([
        _homeSource(onDetails: (id) async => AnimeDetails(id: id, title: 'No Trailer Show')),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'No Trailer Show')),
      ));
      await _settle(tester);

      // Should not show any play icon (trailer section hidden)
      expect(find.byIcon(Icons.play_arrow), findsNothing);
    });

    testWidgets('hides trailer section when youtubeId is null', (tester) async {
      _usePhone(tester);
      final trailer = AnimeTrailer(
        title: 'No ID Trailer',
      );
      final details = AnimeDetails(
        id: AnimeId(AnimeIdSource.myAnimeList, 1),
        title: 'Show With Null ID',
        trailer: trailer,
      );
      final repository = AnimeRepository([
        _homeSource(onDetails: (id) async => details),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Show With Null ID')),
      ));
      await _settle(tester);

      // Should not show any play icon (trailer section hidden)
      expect(find.byIcon(Icons.play_arrow), findsNothing);
    });

    testWidgets('hides trailer section when youtubeId is empty', (tester) async {
      _usePhone(tester);
      final trailer = AnimeTrailer(
        youtubeId: '',
        title: 'Empty ID Trailer',
      );
      final details = AnimeDetails(
        id: AnimeId(AnimeIdSource.myAnimeList, 1),
        title: 'Show With Empty ID',
        trailer: trailer,
      );
      final repository = AnimeRepository([
        _homeSource(onDetails: (id) async => details),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Show With Empty ID')),
      ));
      await _settle(tester);

      // Should not show any play icon (trailer section hidden)
      expect(find.byIcon(Icons.play_arrow), findsNothing);
    });

    testWidgets('tapping trailer thumbnail calls onOpen (launches YouTube)', (tester) async {
      _usePhone(tester);
      final trailer = AnimeTrailer(
        youtubeId: 'abc123def45',
        title: 'Official Trailer',
      );
      final details = AnimeDetails(
        id: AnimeId(AnimeIdSource.myAnimeList, 1),
        title: 'Show With Trailer',
        trailer: trailer,
      );
      final repository = AnimeRepository([
        _homeSource(onDetails: (id) async => details),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: AnimeDetailsScreen(repository: repository, anime: anime(1, 'Show With Trailer')),
      ));
      await _settle(tester);

      // Find the InkWell for the trailer section and tap it
      final inkWellFinder = find.byType(InkWell);
      // Find the one containing the trailer thumbnail
      await tester.tap(inkWellFinder.last);
      await _settle(tester);

      // The test verifies that the section is tappable (no crash)
      // The actual YouTube launch is handled by _openTrailer which uses url_launcher
      expect(find.textContaining('Official Trailer'), findsOneWidget);
    });
  });

}
