import 'package:flutter_test/flutter_test.dart';
import 'package:yuikal/models/anime.dart';
import 'package:yuikal/models/watchlist_entry.dart';

void main() {
  group('WatchlistEntry.tryFromMap', () {
    test('parses valid Supabase row data for every allowed status', () {
      const statuses = {
        'planning': WatchlistEntryStatus.planning,
        'watching': WatchlistEntryStatus.watching,
        'completed': WatchlistEntryStatus.completed,
        'on_hold': WatchlistEntryStatus.onHold,
        'dropped': WatchlistEntryStatus.dropped,
      };

      for (final entry in statuses.entries) {
        final parsed = WatchlistEntry.tryFromMap({
          'provider': 'jikan',
          'provider_anime_id': 42,
          'status': entry.key,
          'created_at': '2026-12-01T10:15:30Z',
        });

        expect(parsed, isNotNull);
        expect(parsed!.provider, AnimeIdSource.myAnimeList);
        expect(parsed.providerAnimeId, 42);
        expect(parsed.animeId, const AnimeId(AnimeIdSource.myAnimeList, 42));
        expect(parsed.status, entry.value);
        expect(parsed.createdAt, DateTime.utc(2026, 12, 1, 10, 15, 30));
      }
    });

    test('parses anilist provider', () {
      final parsed = WatchlistEntry.tryFromMap({
        'provider': 'anilist',
        'provider_anime_id': 9001,
        'status': 'completed',
      });

      expect(parsed, isNotNull);
      expect(parsed!.provider, AnimeIdSource.aniList);
      expect(parsed.providerAnimeId, 9001);
      expect(parsed.animeId, const AnimeId(AnimeIdSource.aniList, 9001));
      expect(parsed.status, WatchlistEntryStatus.completed);
    });

    group('missing and invalid identity fields', () {
      test('falls back to planning and null createdAt when optional fields are missing', () {
        final parsed = WatchlistEntry.tryFromMap({
          'provider': 'jikan',
          'provider_anime_id': 7,
        });

        expect(parsed, isNotNull);
        expect(parsed!.provider, AnimeIdSource.myAnimeList);
        expect(parsed.providerAnimeId, 7);
        expect(parsed.status, WatchlistEntryStatus.planning);
        expect(parsed.createdAt, isNull);
      });

      test('returns null when provider is missing or unknown', () {
        expect(
          WatchlistEntry.tryFromMap({'provider_anime_id': 1}),
          isNull,
        );
        expect(
          WatchlistEntry.tryFromMap({
            'provider': 'kitsu',
            'provider_anime_id': 1,
          }),
          isNull,
        );
        expect(
          WatchlistEntry.tryFromMap({
            'provider': 123,
            'provider_anime_id': 1,
          }),
          isNull,
        );
      });

      test('returns null when provider_anime_id is missing, non-int, or non-positive', () {
        expect(
          WatchlistEntry.tryFromMap({'provider': 'jikan'}),
          isNull,
        );
        expect(
          WatchlistEntry.tryFromMap({
            'provider': 'jikan',
            'provider_anime_id': '1',
          }),
          isNull,
        );
        expect(
          WatchlistEntry.tryFromMap({
            'provider': 'jikan',
            'provider_anime_id': 0,
          }),
          isNull,
        );
        expect(
          WatchlistEntry.tryFromMap({
            'provider': 'jikan',
            'provider_anime_id': -5,
          }),
          isNull,
        );
      });
    });

    group('status parsing', () {
      test('falls back to planning for null, empty, non-string, or unknown status', () {
        for (final raw in [null, '', '   ', 'rewatching', 42]) {
          final parsed = WatchlistEntry.tryFromMap({
            'provider': 'jikan',
            'provider_anime_id': 10,
            'status': raw,
          });
          expect(parsed, isNotNull);
          expect(parsed!.status, WatchlistEntryStatus.planning);
        }
      });

      test('normalizes whitespace and casing for known statuses', () {
        final parsed = WatchlistEntry.tryFromMap({
          'provider': 'jikan',
          'provider_anime_id': 10,
          'status': ' On_Hold ',
        });

        expect(parsed, isNotNull);
        expect(parsed!.status, WatchlistEntryStatus.onHold);
      });
    });

    group('created_at parsing', () {
      test('parses Supabase ISO-8601 timestamps with fractional seconds and offsets', () {
        final parsed = WatchlistEntry.tryFromMap({
          'provider': 'jikan',
          'provider_anime_id': 15,
          'created_at': '2026-12-08T06:30:00.123456+05:30',
        });

        expect(parsed, isNotNull);
        expect(
          parsed!.createdAt,
          DateTime.utc(2026, 12, 8, 1, 0, 0, 123, 456),
        );
      });

      test('accepts DateTime values directly', () {
        final ts = DateTime.utc(2026, 12, 8, 12);
        final parsed = WatchlistEntry.tryFromMap({
          'provider': 'jikan',
          'provider_anime_id': 15,
          'created_at': ts,
        });

        expect(parsed, isNotNull);
        expect(parsed!.createdAt, ts);
      });

      test('returns null for null, empty, non-string, or malformed created_at', () {
        for (final raw in [null, '', '   ', 'not-a-date', 1733630400]) {
          final parsed = WatchlistEntry.tryFromMap({
            'provider': 'jikan',
            'provider_anime_id': 15,
            'created_at': raw,
          });
          expect(parsed, isNotNull);
          expect(parsed!.createdAt, isNull);
        }
      });
    });
  });
}
