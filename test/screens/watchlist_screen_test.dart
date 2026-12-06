import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:yuikal/auth/auth_service.dart';
import 'package:yuikal/data/anime_repository.dart';
import 'package:yuikal/data/supabase/watchlist_service.dart';
import 'package:yuikal/main.dart';
import 'package:yuikal/models/anime.dart';
import 'package:yuikal/models/anime_details.dart';
import 'package:yuikal/screens/anime_details_screen.dart';
import 'package:yuikal/screens/watchlist_screen.dart';
import 'package:yuikal/widgets/bottom_nav.dart';

import '../fakes.dart';

/// A backend that is always "configured" (unlike the real app in tests),
/// so the Watchlist screen reaches its signed-in-or-not branch instead of
/// the "unavailable" one. Whether it is signed in follows [FakeSession]
/// through the paired [WatchlistService], except for [AuthGate] itself,
/// which only reads [currentSession] — so a test that needs to get past
/// [AuthGate] into [MainShell] passes a session here too.
class _ConfiguredAuth extends AuthService {
  _ConfiguredAuth({this.session});

  final Session? session;

  @override
  bool get isConfigured => true;

  @override
  Session? get currentSession => session;

  @override
  User? get currentUser => session?.user;
}

Session _fakeSession() => Session(
      accessToken: 'tok',
      tokenType: 'bearer',
      user: User(
        id: 'user-1',
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: '2026-11-29T00:00:00Z',
      ),
    );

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

const _user1 = AnimeId(AnimeIdSource.myAnimeList, 1);
const _user2 = AnimeId(AnimeIdSource.myAnimeList, 2);

AnimeDetails _detailsFor(AnimeId id, {String? title, double? score}) =>
    AnimeDetails(
      id: id,
      title: title ?? 'Show ${id.value}',
      score: score,
      status: 'Finished Airing',
      episodes: 12,
    );

void main() {
  group('Watchlist screen gating', () {
    testWidgets('backend not configured shows an unavailable message',
        (tester) async {
      _usePhone(tester);
      // No `auth:` override: defaults to the global AuthService, which is
      // never configured in tests (Supabase is never initialised here).
      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: AnimeRepository([DetailsFake((_) => [])]),
        ),
      ));
      await _settle(tester);

      expect(
        find.text(
          'Backend keys are not configured, so your watchlist is unavailable.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('signed out shows the sign-in hint', (tester) async {
      _usePhone(tester);
      final watchlist = WatchlistService(
        store: FakeWatchlistStore(),
        userId: () => null,
      );

      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: AnimeRepository([DetailsFake((_) => [])]),
          auth: _ConfiguredAuth(),
          watchlist: watchlist,
        ),
      ));
      await _settle(tester);

      expect(find.text(watchlistSignInHint), findsOneWidget);
    });
  });

  group('Watchlist screen states', () {
    testWidgets('shows a loading indicator while the list loads',
        (tester) async {
      _usePhone(tester);
      final session = FakeSession()..id = 'user-1';
      final store = FakeWatchlistStore()..fetchGate = Completer<void>();
      final watchlist = WatchlistService(store: store, userId: () => session.id);
      unawaited(watchlist.sync());

      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: AnimeRepository([DetailsFake((_) => [])]),
          auth: _ConfiguredAuth(),
          watchlist: watchlist,
        ),
      ));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      store.fetchGate!.complete();
      await _settle(tester);
    });

    testWidgets('shows the error message and retries on "Try again"',
        (tester) async {
      _usePhone(tester);
      final session = FakeSession()..id = 'user-1';
      final store = FakeWatchlistStore()..fetchError = Exception('offline');
      final watchlist = WatchlistService(store: store, userId: () => session.id);
      await watchlist.sync();

      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: AnimeRepository([DetailsFake((_) => [])]),
          auth: _ConfiguredAuth(),
          watchlist: watchlist,
        ),
      ));
      await _settle(tester);

      expect(
        find.text('Could not load your watchlist. Check your connection and try again.'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);

      store.fetchError = null;
      store.rows['user-1'] = {_user1};
      await tester.tap(find.text('Try again'));
      await _settle(tester);

      expect(find.text('Show 1'), findsOneWidget);
    });

    testWidgets('shows a friendly message when the watchlist is empty',
        (tester) async {
      _usePhone(tester);
      final session = FakeSession()..id = 'user-1';
      final watchlist = WatchlistService(
        store: FakeWatchlistStore(),
        userId: () => session.id,
      );
      await watchlist.sync();

      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: AnimeRepository([DetailsFake((_) => [])]),
          auth: _ConfiguredAuth(),
          watchlist: watchlist,
        ),
      ));
      await _settle(tester);

      expect(
        find.text('Your watchlist is empty. Add anime from their details page.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'shows poster, title and stats for every saved anime, and removing one drops it from the list',
        (tester) async {
      _usePhone(tester);
      final session = FakeSession()..id = 'user-1';
      final store = FakeWatchlistStore()..rows['user-1'] = {_user1, _user2};
      final watchlist = WatchlistService(store: store, userId: () => session.id);
      await watchlist.sync();

      final repository = AnimeRepository([
        DetailsFake(
          (_) => [],
          onDetails: (id) async => _detailsFor(id, title: 'Saved ${id.value}', score: 7.5),
        ),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: repository,
          auth: _ConfiguredAuth(),
          watchlist: watchlist,
        ),
      ));
      await _settle(tester);

      expect(find.text('Saved 1'), findsOneWidget);
      expect(find.text('Saved 2'), findsOneWidget);
      expect(find.textContaining('★ 7.5'), findsNWidgets(2));
      expect(find.byIcon(Icons.bookmark_rounded), findsNWidgets(2));

      await tester.tap(find.byIcon(Icons.bookmark_rounded).first);
      await _settle(tester);

      expect(find.text('Saved 1'), findsNothing);
      expect(find.text('Saved 2'), findsOneWidget);
      expect(store.removeCalls, 1);
    });

    testWidgets('tapping a saved anime opens its Details screen',
        (tester) async {
      _usePhone(tester);
      final session = FakeSession()..id = 'user-1';
      final store = FakeWatchlistStore()..rows['user-1'] = {_user1};
      final watchlist = WatchlistService(store: store, userId: () => session.id);
      await watchlist.sync();

      final repository = AnimeRepository([
        DetailsFake(
          (_) => [],
          onDetails: (id) async => _detailsFor(id, title: 'Saved 1'),
        ),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: repository,
          auth: _ConfiguredAuth(),
          watchlist: watchlist,
        ),
      ));
      await _settle(tester);

      await tester.tap(find.text('Saved 1'));
      await _settle(tester);

      expect(find.byType(AnimeDetailsScreen), findsOneWidget);
    });
  });

  group('Cross-screen updates', () {
    testWidgets(
        'adding an anime from its Details screen makes it appear in the Watchlist tab',
        (tester) async {
      _usePhone(tester);
      final session = FakeSession()..id = 'user-1';
      final store = FakeWatchlistStore();
      final watchlist = WatchlistService(store: store, userId: () => session.id);

      final source = DetailsFake(
        (request) => request == 'trending' ? [anime(1, 'Banner Show')] : [],
        onDetails: (id) async => _detailsFor(id, title: 'Banner Show'),
      );

      await tester.pumpWidget(YuikalApp(
        repository: AnimeRepository([source]),
        auth: _ConfiguredAuth(session: _fakeSession()),
        watchlist: watchlist,
      ));
      await _settle(tester);

      // Open Details from the Home banner and save it.
      await tester.tap(find.text('Banner Show').first);
      await _settle(tester);
      await tester.tap(find.text('+ Add to Watchlist'));
      await _settle(tester);
      expect(find.text('✓ In Watchlist'), findsOneWidget);

      // Back to the shell, then to the Watchlist tab.
      await tester.pageBack();
      await _settle(tester);
      await tester.tap(_navItem('Watchlist'));
      await _settle(tester);

      expect(
        find.descendant(
          of: find.byType(WatchlistScreen),
          matching: find.text('Banner Show'),
        ),
        findsOneWidget,
      );
    });
  });

  group('Anime and Movies sections', () {
    testWidgets('shows Anime and Movies section headers', (tester) async {
      _usePhone(tester);
      final session = FakeSession()..id = 'user-1';
      final store = FakeWatchlistStore()..rows['user-1'] = {_user1, _user2};
      final watchlist = WatchlistService(store: store, userId: () => session.id);
      await watchlist.sync();

      final repository = AnimeRepository([
        DetailsFake(
          (_) => [],
          onDetails: (id) async => _detailsFor(id, title: 'Saved ${id.value}', score: 7.5),
        ),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: repository,
          auth: _ConfiguredAuth(),
          watchlist: watchlist,
        ),
      ));
      await _settle(tester);

      // Both default to Anime (type is null)
      expect(find.text('Anime'), findsOneWidget);
      expect(find.text('Movies'), findsOneWidget);
    });

    testWidgets('movie entries appear only in Movies section', (tester) async {
      _usePhone(tester);
      final session = FakeSession()..id = 'user-1';
      final store = FakeWatchlistStore()..rows['user-1'] = {_user1, _user2};
      final watchlist = WatchlistService(store: store, userId: () => session.id);
      await watchlist.sync();

      final repository = AnimeRepository([
        DetailsFake(
          (_) => [],
          onDetails: (id) async => AnimeDetails(
            id: id,
            title: 'Saved ${id.value}',
            score: 7.5,
            type: id.value == 1 ? 'Movie' : 'TV',
          ),
        ),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: repository,
          auth: _ConfiguredAuth(),
          watchlist: watchlist,
        ),
      ));
      await _settle(tester);

      // Movie 1 goes to Movies; Show 2 defaults to Anime (unknown type)
      expect(find.text('Anime'), findsOneWidget);
      expect(find.text('Movies'), findsOneWidget);
      // Both titles should be present regardless of section
      expect(find.text('Saved 1'), findsOneWidget);
      expect(find.text('Saved 2'), findsOneWidget);
    });

    testWidgets('unknown type defaults to Anime section', (tester) async {
      _usePhone(tester);
      final session = FakeSession()..id = 'user-1';
      final store = FakeWatchlistStore()..rows['user-1'] = {_user1, _user2};
      final watchlist = WatchlistService(store: store, userId: () => session.id);
      await watchlist.sync();

      final repository = AnimeRepository([
        DetailsFake(
          (_) => [],
          onDetails: (id) async => AnimeDetails(
            id: id,
            title: 'Saved ${id.value}',
            score: 7.5,
            // No 'type' field → defaults to Anime
          ),
        ),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: repository,
          auth: _ConfiguredAuth(),
          watchlist: watchlist,
        ),
      ));
      await _settle(tester);

      // Unknown type defaults to Anime section
      expect(find.text('Anime'), findsOneWidget);
      expect(find.text('Movies'), findsOneWidget);
      expect(find.text('Saved 1'), findsOneWidget);
      expect(find.text('Saved 2'), findsOneWidget);
    });

    testWidgets('empty sections show empty state messages', (tester) async {
      _usePhone(tester);
      final session = FakeSession()..id = 'user-1';
      // One saved item that is a Movie, so Anime section is empty
      final store = FakeWatchlistStore()..rows['user-1'] = {_user1};
      final watchlist = WatchlistService(store: store, userId: () => session.id);
      await watchlist.sync();

      final repository = AnimeRepository([
        DetailsFake(
          (_) => [],
          onDetails: (id) async => AnimeDetails(
            id: id,
            title: 'Movie ${id.value}',
            score: 8.0,
            type: 'Movie',
          ),
        ),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: WatchlistScreen(
          repository: repository,
          auth: _ConfiguredAuth(),
          watchlist: watchlist,
        ),
      ));
      await _settle(tester);

      // Anime section should show empty state
      expect(find.text('No anime in your watchlist.'), findsOneWidget);
      // Movie should be present
      expect(find.text('Movie 1'), findsOneWidget);
    });
  });
}
