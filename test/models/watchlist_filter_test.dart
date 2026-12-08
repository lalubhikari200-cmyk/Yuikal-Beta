import 'package:flutter_test/flutter_test.dart';
import 'package:yuikal/models/anime.dart';
import 'package:yuikal/models/anime_details.dart';
import 'package:yuikal/models/watchlist_entry.dart';
import 'package:yuikal/models/watchlist_filter.dart';

WatchlistEntry _entry(
  int id, {
  AnimeIdSource provider = AnimeIdSource.myAnimeList,
  WatchlistEntryStatus status = WatchlistEntryStatus.planning,
  DateTime? createdAt,
}) => WatchlistEntry(
  provider: provider,
  providerAnimeId: id,
  status: status,
  createdAt: createdAt,
);

AnimeDetails _details(
  int id, {
  AnimeIdSource provider = AnimeIdSource.myAnimeList,
  String title = '',
  String? type,
  double? score,
}) => AnimeDetails(
  id: AnimeId(provider, id),
  title: title,
  type: type,
  score: score,
);

void main() {
  group('Category filters', () {
    final tvEntry = _entry(1, status: WatchlistEntryStatus.watching);
    final movieEntry = _entry(2, status: WatchlistEntryStatus.completed);
    final untypedEntry = _entry(
      3,
      provider: AnimeIdSource.aniList,
      status: WatchlistEntryStatus.planning,
    );
    final unresolvedEntry = _entry(4, status: WatchlistEntryStatus.dropped);
    final entries = [tvEntry, movieEntry, untypedEntry, unresolvedEntry];

    final detailsById = <AnimeId, AnimeDetails?>{
      tvEntry.animeId: _details(1, title: 'TV Show', type: 'TV'),
      movieEntry.animeId: _details(2, title: 'Film', type: ' Movie '),
      untypedEntry.animeId: _details(
        3,
        provider: AnimeIdSource.aniList,
        title: 'Unknown Type Show',
        type: null,
      ),
      unresolvedEntry.animeId: null,
    };

    test('all returns every entry including unresolved details', () {
      final result = filterWatchlist(
        entries,
        detailsById: detailsById,
        category: WatchlistCategoryFilter.all,
      );
      expect(result, [tvEntry, movieEntry, untypedEntry, unresolvedEntry]);
    });

    test('anime includes non-movie and untyped resolved entries, excludes movies and unresolved', () {
      final result = filterWatchlist(
        entries,
        detailsById: detailsById,
        category: WatchlistCategoryFilter.anime,
      );
      expect(result, [tvEntry, untypedEntry]);
    });

    test('movies includes only movie entries (case-insensitive)', () {
      final result = filterWatchlist(
        entries,
        detailsById: detailsById,
        category: WatchlistCategoryFilter.movies,
      );
      expect(result, [movieEntry]);
    });
  });

  group('Status filters', () {
    final planning = _entry(1, status: WatchlistEntryStatus.planning);
    final watching = _entry(2, status: WatchlistEntryStatus.watching);
    final completed = _entry(3, status: WatchlistEntryStatus.completed);
    final onHold = _entry(4, status: WatchlistEntryStatus.onHold);
    final dropped = _entry(5, status: WatchlistEntryStatus.dropped);
    final entries = [planning, watching, completed, onHold, dropped];

    test('null status returns all entries', () {
      final result = filterWatchlist(entries, status: null);
      expect(result, entries);
    });

    test('filters each WatchlistEntryStatus accurately including dropped', () {
      expect(filterWatchlist(entries, status: WatchlistEntryStatus.planning), [
        planning,
      ]);
      expect(filterWatchlist(entries, status: WatchlistEntryStatus.watching), [
        watching,
      ]);
      expect(filterWatchlist(entries, status: WatchlistEntryStatus.completed), [
        completed,
      ]);
      expect(filterWatchlist(entries, status: WatchlistEntryStatus.onHold), [
        onHold,
      ]);
      expect(filterWatchlist(entries, status: WatchlistEntryStatus.dropped), [
        dropped,
      ]);
    });

    test('combines category and status filters in queryWatchlist', () {
      final animeWatching = _entry(1, status: WatchlistEntryStatus.watching);
      final movieWatching = _entry(2, status: WatchlistEntryStatus.watching);
      final movieDropped = _entry(3, status: WatchlistEntryStatus.dropped);
      final detailsById = {
        animeWatching.animeId: _details(1, title: 'Series', type: 'TV'),
        movieWatching.animeId: _details(2, title: 'Movie A', type: 'Movie'),
        movieDropped.animeId: _details(3, title: 'Movie B', type: 'Movie'),
      };

      expect(
        queryWatchlist(
          [animeWatching, movieWatching, movieDropped],
          detailsById: detailsById,
          category: WatchlistCategoryFilter.movies,
          status: WatchlistEntryStatus.watching,
        ),
        [movieWatching],
      );
    });
  });

  group('Sorting', () {
    test('recentlyAdded sorts newest createdAt first and places null last deterministically', () {
      final oldest = _entry(1, createdAt: DateTime.utc(2026, 12, 1));
      final newest = _entry(2, createdAt: DateTime.utc(2026, 12, 3));
      final tieA = _entry(
        10,
        provider: AnimeIdSource.aniList,
        createdAt: DateTime.utc(2026, 12, 2),
      );
      final tieB = _entry(
        5,
        provider: AnimeIdSource.myAnimeList,
        createdAt: DateTime.utc(2026, 12, 2),
      );
      final nullA = _entry(20);
      final nullB = _entry(15);

      final forward = sortWatchlist([
        oldest,
        nullA,
        tieB,
        newest,
        nullB,
        tieA,
      ], sort: WatchlistSort.recentlyAdded);
      final reversed = sortWatchlist([
        tieA,
        nullB,
        newest,
        tieB,
        nullA,
        oldest,
      ], sort: WatchlistSort.recentlyAdded);

      final expected = [newest, tieA, tieB, oldest, nullB, nullA];
      expect(forward, expected);
      expect(reversed, expected);
    });

    test('titleAscending sorts case-insensitively and places missing/empty titles last', () {
      final z = _entry(1);
      final a = _entry(2);
      final bUpper = _entry(3);
      final bLower = _entry(4);
      final emptyTitle = _entry(5);
      final unresolved = _entry(6);

      final detailsById = {
        z.animeId: _details(1, title: 'Zankyou'),
        a.animeId: _details(2, title: '  attack on titan'),
        bUpper.animeId: _details(3, title: 'Bleach'),
        bLower.animeId: _details(4, title: 'bleach'),
        emptyTitle.animeId: _details(5, title: '   '),
      };

      final forward = sortWatchlist(
        [unresolved, z, bLower, emptyTitle, a, bUpper],
        detailsById: detailsById,
        sort: WatchlistSort.titleAscending,
      );
      final reversed = sortWatchlist(
        [bUpper, a, emptyTitle, bLower, z, unresolved],
        detailsById: detailsById,
        sort: WatchlistSort.titleAscending,
      );

      final expected = [a, bUpper, bLower, z, emptyTitle, unresolved];
      expect(forward, expected);
      expect(reversed, expected);
    });

    test('highestScore sorts descending, handles 0.0/NaN/null safely, and breaks ties by title then identity', () {
      final top = _entry(1);
      final tieZ = _entry(2);
      final tieA = _entry(3);
      final zeroScore = _entry(4);
      final nullScore = _entry(5);
      final nanScore = _entry(6);
      final unresolved = _entry(7);

      final detailsById = {
        top.animeId: _details(1, title: 'Top', score: 9.3),
        tieZ.animeId: _details(2, title: 'Zeta', score: 8.5),
        tieA.animeId: _details(3, title: 'Alpha', score: 8.5),
        zeroScore.animeId: _details(4, title: 'Zero', score: 0.0),
        nullScore.animeId: _details(5, title: 'Unrated', score: null),
        nanScore.animeId: _details(6, title: 'Broken', score: double.nan),
      };

      final forward = sortWatchlist(
        [unresolved, nullScore, tieZ, zeroScore, nanScore, top, tieA],
        detailsById: detailsById,
        sort: WatchlistSort.highestScore,
      );
      final reversed = sortWatchlist(
        [tieA, top, nanScore, zeroScore, tieZ, nullScore, unresolved],
        detailsById: detailsById,
        sort: WatchlistSort.highestScore,
      );

      final expected = [
        top,
        tieA,
        tieZ,
        zeroScore,
        nanScore,
        nullScore,
        unresolved,
      ];
      expect(forward, expected);
      expect(reversed, expected);
    });

    test('does not mutate input list', () {
      final input = [_entry(2), _entry(1)];
      final snapshot = List<WatchlistEntry>.from(input);

      final sorted = sortWatchlist(input, sort: WatchlistSort.recentlyAdded);

      expect(input, snapshot);
      expect(sorted, [_entry(1), _entry(2)]);
    });
  });

  group('Counts and edge cases', () {
    test('handles empty lists safely across filters, sorting, and counts', () {
      expect(
        queryWatchlist(
          const [],
          category: WatchlistCategoryFilter.movies,
          status: WatchlistEntryStatus.dropped,
          sort: WatchlistSort.highestScore,
        ),
        isEmpty,
      );

      final counts = calculateWatchlistCounts(const []);
      expect(counts.all, 0);
      expect(counts.anime, 0);
      expect(counts.movies, 0);
      expect(counts.allStatuses, 0);
      for (final status in WatchlistEntryStatus.values) {
        expect(counts.forStatus(status), 0);
      }
    });

    test(
      'calculates category and status counts consistently with active filters',
      () {
        final entries = [
          _entry(1, status: WatchlistEntryStatus.watching),
          _entry(2, status: WatchlistEntryStatus.watching),
          _entry(3, status: WatchlistEntryStatus.completed),
          _entry(4, status: WatchlistEntryStatus.onHold),
          _entry(5, status: WatchlistEntryStatus.dropped),
          _entry(6, status: WatchlistEntryStatus.planning), // unresolved
        ];
        final detailsById = {
          entries[0].animeId: _details(1, title: 'Anime 1', type: 'TV'),
          entries[1].animeId: _details(2, title: 'Movie 1', type: 'Movie'),
          entries[2].animeId: _details(3, title: 'Anime 2', type: 'OVA'),
          entries[3].animeId: _details(4, title: 'Movie 2', type: 'movie'),
          entries[4].animeId: _details(5, title: 'Anime 3'),
        };

        // Unfiltered counts
        final allCounts = calculateWatchlistCounts(
          entries,
          detailsById: detailsById,
        );
        expect(allCounts.all, 6);
        expect(allCounts.anime, 3);
        expect(allCounts.movies, 2);
        expect(allCounts.planning, 1);
        expect(allCounts.watching, 2);
        expect(allCounts.completed, 1);
        expect(allCounts.onHold, 1);
        expect(allCounts.dropped, 1);
        expect(allCounts.allStatuses, 6);

        // Category counts filtered by active status (`watching`)
        final watchingCounts = calculateWatchlistCounts(
          entries,
          detailsById: detailsById,
          status: WatchlistEntryStatus.watching,
        );
        expect(watchingCounts.all, 2);
        expect(watchingCounts.anime, 1);
        expect(watchingCounts.movies, 1);
        expect(
          watchingCounts.forCategory(WatchlistCategoryFilter.anime),
          filterWatchlist(
            entries,
            detailsById: detailsById,
            category: WatchlistCategoryFilter.anime,
            status: WatchlistEntryStatus.watching,
          ).length,
        );

        // Status counts filtered by active category (`movies`)
        final movieCounts = calculateWatchlistCounts(
          entries,
          detailsById: detailsById,
          category: WatchlistCategoryFilter.movies,
        );
        expect(movieCounts.allStatuses, 2);
        expect(movieCounts.watching, 1);
        expect(movieCounts.onHold, 1);
        expect(movieCounts.planning, 0);
        expect(movieCounts.completed, 0);
        expect(movieCounts.dropped, 0);
        for (final status in WatchlistEntryStatus.values) {
          expect(
            movieCounts.forStatus(status),
            filterWatchlist(
              entries,
              detailsById: detailsById,
              category: WatchlistCategoryFilter.movies,
              status: status,
            ).length,
          );
        }
      },
    );

    test('equals and hashCode on WatchlistCounts work as expected', () {
      final a = calculateWatchlistCounts([_entry(1)]);
      final b = calculateWatchlistCounts([_entry(1)]);
      final c = calculateWatchlistCounts([_entry(1), _entry(2)]);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });
  });
}
