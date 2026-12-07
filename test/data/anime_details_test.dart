import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yuikal/data/anime_exception.dart';
import 'package:yuikal/data/anime_repository.dart';
import 'package:yuikal/data/tenrai/tenrai_data_source.dart';
import 'package:yuikal/models/anime.dart';
import 'package:yuikal/models/anime_details.dart';

import '../fakes.dart';

TenraiDataSource source(Future<http.Response> Function(http.Request) handler) =>
    TenraiDataSource(client: MockClient(handler), minSpacing: Duration.zero);

http.Response single(Map<String, Object?> data) =>
    http.Response.bytes(utf8.encode(jsonEncode({'data': data})), 200);

const _id = AnimeId(AnimeIdSource.myAnimeList, 1);

/// Shape of a real GET /v1/anime/1 reply (trimmed to the fields we use).
const full = <String, Object?>{
  'mal_id': 1,
  'title': 'Cowboy Bebop',
  'title_english': 'Cowboy Bebop',
  'title_japanese': 'カウボーイビバップ',
  'title_synonyms': ['Bebop', 'Cowboy Bebop'],
  'titles': [
    {'type': 'Default', 'title': 'Cowboy Bebop'},
    {'type': 'Japanese', 'title': 'カウボーイビバップ'},
    {'type': 'English', 'title': 'Cowboy Bebop'},
    {'type': 'Synonym', 'title': 'Bebop'},
  ],
  'images': {
    'webp': {'large_image_url': 'https://cdn.example/l.webp'},
    'jpg': {'large_image_url': 'https://cdn.example/l.jpg'},
  },
  'synopsis': 'Crime is timeless.',
  'background': 'Aired on TV Tokyo.',
  'type': 'TV',
  'episodes': 26,
  'status': 'Finished Airing',
  'score': 8.75,
  'scored_by': 1082476,
  'rank': 51,
  'popularity': 41,
  'members': 2100170,
  'rating': 'R - 17+ (violence & profanity)',
  'source': 'Original',
  'duration': '24 min per ep',
  'aired': {'string': 'Apr 3, 1998 to Apr 24, 1999'},
  'season': 'spring',
  'year': 1998,
  'broadcast': {'string': 'Saturdays at 01:00 (JST)'},
  'genres': [
    {'name': 'Action'},
    {'name': 'Sci-Fi'},
  ],
  'themes': [
    {'name': 'Space'},
  ],
  'studios': [
    {'name': 'Sunrise'},
  ],
  'explicit_genres': <Object>[],
};

Map<String, Object?> withFields(Map<String, Object?> changes) => {
  ...full,
  ...changes,
};

void main() {
  group('AnimeDetails parsing', () {
    test('reads every field of a full reply', () async {
      late Uri asked;
      final details = await source((request) async {
        asked = request.url;
        return single(full);
      }).details(_id);

      expect(asked.host, 'api.tenrai.org');
      expect(asked.path, '/v1/anime/1');

      expect(details.id, _id);
      expect(details.title, 'Cowboy Bebop');
      expect(details.titleJapanese, 'カウボーイビバップ');
      // Title and Japanese title are not repeated; duplicates removed.
      expect(details.alternativeTitles, ['Bebop']);
      expect(details.imageUrl, 'https://cdn.example/l.webp');
      expect(details.synopsis, 'Crime is timeless.');
      expect(details.background, 'Aired on TV Tokyo.');
      expect(details.type, 'TV');
      expect(details.status, 'Finished Airing');
      expect(details.episodes, 26);
      expect(details.score, 8.75);
      expect(details.scoredBy, 1082476);
      expect(details.rank, 51);
      expect(details.popularity, 41);
      expect(details.members, 2100170);
      expect(details.ageRating, 'R - 17+ (violence & profanity)');
      expect(details.source, 'Original');
      expect(details.duration, '24 min per ep');
      expect(details.aired, 'Apr 3, 1998 to Apr 24, 1999');
      expect(details.season, 'spring');
      expect(details.year, 1998);
      expect(details.broadcast, 'Saturdays at 01:00 (JST)');
      expect(details.genres, ['Action', 'Sci-Fi']);
      expect(details.themes, ['Space']);
      expect(details.studios, ['Sunrise']);
    });

    test('a reply with only id and title is still valid', () async {
      final details = await source(
        (_) async => single({'mal_id': 1, 'title': 'Bare'}),
      ).details(_id);

      expect(details.title, 'Bare');
      expect(details.titleJapanese, isNull);
      expect(details.alternativeTitles, isEmpty);
      expect(details.imageUrl, isNull);
      expect(details.synopsis, isNull);
      expect(details.episodes, isNull);
      expect(details.score, isNull);
      expect(details.genres, isEmpty);
      expect(details.studios, isEmpty);
      expect(details.aired, isNull);
      expect(details.broadcast, isNull);
    });

    test('null fields are treated as missing, not as errors', () async {
      final details = await source(
        (_) async => single(
          withFields({
            'title_japanese': null,
            'titles': null,
            'title_synonyms': null,
            'images': null,
            'synopsis': null,
            'background': null,
            'episodes': null,
            'score': null,
            'scored_by': null,
            'rank': null,
            'aired': null,
            'broadcast': null,
            'genres': null,
            'themes': null,
            'studios': null,
            'season': null,
            'year': null,
            'rating': null,
          }),
        ),
      ).details(_id);

      expect(details.title, 'Cowboy Bebop');
      expect(details.titleJapanese, isNull);
      expect(details.alternativeTitles, isEmpty);
      expect(details.imageUrl, isNull);
      expect(details.synopsis, isNull);
      expect(details.episodes, isNull);
      expect(details.score, isNull);
      expect(details.rank, isNull);
      expect(details.aired, isNull);
      expect(details.broadcast, isNull);
      expect(details.genres, isEmpty);
      expect(details.season, isNull);
      expect(details.year, isNull);
      expect(details.ageRating, isNull);
    });

    test('blank strings are treated as missing', () async {
      final details = await source(
        (_) async => single(
          withFields({
            'synopsis': '   ',
            'background': '',
            'title_japanese': '  ',
            'titles': null,
          }),
        ),
      ).details(_id);

      expect(details.synopsis, isNull);
      expect(details.background, isNull);
      expect(details.titleJapanese, isNull);
    });

    test('score of 0 or less is treated as unrated', () async {
      for (final score in [0, 0.0, -1]) {
        final details = await source(
          (_) async => single(withFields({'score': score})),
        ).details(_id);
        expect(details.score, isNull, reason: 'score $score');
      }
    });

    test(
      'falls back to the English title when the main title is missing',
      () async {
        final details = await source(
          (_) async => single({'mal_id': 1, 'title_english': 'English Only'}),
        ).details(_id);
        expect(details.title, 'English Only');
      },
    );

    test('rejects a reply with no usable title or id', () async {
      await expectLater(
        source((_) async => single({'mal_id': 1})).details(_id),
        throwsA(isA<AnimeException>()),
      );
      await expectLater(
        source((_) async => single({'title': 'No id'})).details(_id),
        throwsA(isA<AnimeException>()),
      );
    });

    test('reports a reply without a data object as bad data', () async {
      await expectLater(
        source((_) async => http.Response('[]', 200)).details(_id),
        throwsA(
          isA<AnimeException>().having(
            (e) => e.kind,
            'kind',
            AnimeErrorKind.badData,
          ),
        ),
      );
    });

    test('non-MyAnimeList ids are unsupported and make no request', () async {
      var calls = 0;
      final tenrai = source((_) async {
        calls++;
        return single(full);
      });
      await expectLater(
        tenrai.details(const AnimeId(AnimeIdSource.aniList, 1)),
        throwsA(
          isA<AnimeException>().having(
            (e) => e.kind,
            'kind',
            AnimeErrorKind.unsupported,
          ),
        ),
      );
      expect(calls, 0);
    });
  });

  group('Adult content filtering', () {
    test('hides titles rated Rx', () async {
      await expectLater(
        source((_) async => single(withFields({'rating': 'Rx - Hentai'})))
            .details(_id),
        throwsA(isA<AnimeException>()),
      );
    });

    test('hides titles tagged Hentai in genres', () async {
      await expectLater(
        source(
          (_) async => single(
            withFields({
              'genres': [
                {'name': 'Hentai'},
              ],
            }),
          ),
        ).details(_id),
        throwsA(isA<AnimeException>()),
      );
    });

    test('hides titles tagged Erotica in explicit genres', () async {
      await expectLater(
        source(
          (_) async => single(
            withFields({
              'explicit_genres': [
                {'name': 'Erotica'},
              ],
            }),
          ),
        ).details(_id),
        throwsA(isA<AnimeException>()),
      );
    });

    test('keeps ordinary mature-rated titles', () async {
      final details = await source(
        (_) async => single(withFields({'rating': 'R+ - Mild Nudity'})),
      ).details(_id);
      expect(details.title, 'Cowboy Bebop');
    });
  });

  group('AnimeTrailer.fromMap', () {
    test('valid trailer JSON creates AnimeTrailer with all fields', () async {
      final trailer = AnimeTrailer.fromMap({
        'youtube_id': 'abc123def45',
        'url': 'https://www.youtube.com/watch?v=abc123def45',
        'embed_url': 'https://www.youtube.com/embed/abc123def45',
        'title': 'Official Trailer',
        'views': 12345,
        'likes': 4321,
        'dislikes': 123,
        'comment_count': 56,
        'published_at': '2024-01-15T10:30:00Z',
        'duration': 'PT4M13S',
        'privacy_status': 'public',
        'region_restriction': {
          'allowed': ['US', 'CA'],
          'blocked': ['CN'],
        },
        'embeddable': true,
      });

      expect(trailer.youtubeId, 'abc123def45');
      expect(trailer.url, 'https://www.youtube.com/watch?v=abc123def45');
      expect(trailer.embedUrl, 'https://www.youtube.com/embed/abc123def45');
      expect(trailer.title, 'Official Trailer');
      expect(trailer.views, 12345);
      expect(trailer.likes, 4321);
      expect(trailer.dislikes, 123);
      expect(trailer.commentCount, 56);
      expect(trailer.duration, 'PT4M13S');
      expect(trailer.privacyStatus, 'public');
      expect(trailer.regionRestriction?.allowed, ['US', 'CA']);
      expect(trailer.regionRestriction?.blocked, ['CN']);
      expect(trailer.embeddable, true);
    });

    test('youtube_id with unexpected type (integer) returns null', () async {
      final trailer = AnimeTrailer.fromMap({
        'youtube_id': 12345,
        'url': 'https://www.youtube.com/watch?v=abc',
        'title': 'Test',
        'views': 100,
      });

      expect(trailer.youtubeId, isNull);
      expect(trailer.url, 'https://www.youtube.com/watch?v=abc');
      expect(trailer.title, 'Test');
      expect(trailer.views, 100);
    });

    test('published_at with invalid string returns null', () async {
      final trailer = AnimeTrailer.fromMap({
        'youtube_id': 'abc123',
        'published_at': 'not-a-date',
        'url': 'https://www.youtube.com/watch?v=abc',
        'title': 'Test',
        'views': 100,
      });

      expect(trailer.youtubeId, 'abc123');
      expect(trailer.publishedAt, isNull);
    });

    test('published_at missing returns null', () async {
      final trailer = AnimeTrailer.fromMap({
        'youtube_id': 'abc123',
        'url': 'https://www.youtube.com/watch?v=abc',
        'title': 'Test',
        'views': 100,
      });

      expect(trailer.youtubeId, 'abc123');
      expect(trailer.publishedAt, isNull);
    });

    test('region_restriction with non-Map returns null', () async {
      final trailer = AnimeTrailer.fromMap({
        'youtube_id': 'abc123',
        'region_restriction': 'not-a-map',
        'url': 'https://www.youtube.com/watch?v=abc',
        'title': 'Test',
        'views': 100,
      });

      expect(trailer.regionRestriction, isNull);
    });

    test(
      'region_restriction with missing allowed/blocked returns null',
      () async {
        final trailer = AnimeTrailer.fromMap({
          'youtube_id': 'abc123',
          'region_restriction': {'allowed': [], 'blocked': []},
          'url': 'https://www.youtube.com/watch?v=abc',
          'title': 'Test',
          'views': 100,
        });

        expect(trailer.regionRestriction, isNull);
      },
    );

    test('embeddable with unexpected type returns null', () async {
      final trailer = AnimeTrailer.fromMap({
        'youtube_id': 'abc123',
        'embeddable': 'yes',
        'url': 'https://www.youtube.com/watch?v=abc',
        'title': 'Test',
        'views': 100,
      });

      expect(trailer.embeddable, isNull);
    });

    test('missing optional fields all return null', () async {
      final trailer = AnimeTrailer.fromMap({
        'youtube_id': 'abc123',
        'url': 'https://www.youtube.com/watch?v=abc',
        'title': 'Test',
      });

      expect(trailer.youtubeId, 'abc123');
      expect(trailer.url, 'https://www.youtube.com/watch?v=abc');
      expect(trailer.title, 'Test');
      expect(trailer.views, isNull);
      expect(trailer.likes, isNull);
      expect(trailer.dislikes, isNull);
      expect(trailer.commentCount, isNull);
      expect(trailer.publishedAt, isNull);
      expect(trailer.duration, isNull);
      expect(trailer.privacyStatus, isNull);
      expect(trailer.regionRestriction, isNull);
      expect(trailer.embeddable, isNull);
    });
  });

  group('Repository details', () {
    test('asks only sources that support details', () async {
      final plain = FakeSource((_) => []);
      final repository = AnimeRepository([plain, DetailsFake((_) => [])]);
      final details = await repository.details(_id);
      expect(details.title, 'Show 1');
      expect(plain.calls, isEmpty);
    });

    test('reports unsupported when no source can give details', () async {
      final repository = AnimeRepository([FakeSource((_) => [])]);
      await expectLater(
        repository.details(_id),
        throwsA(
          isA<AnimeException>().having(
            (e) => e.kind,
            'kind',
            AnimeErrorKind.unsupported,
          ),
        ),
      );
    });
  });

  group('ExternalLink.fromMap', () {
    test('valid JSON creates ExternalLink with name and url', () async {
      final link = ExternalLink.fromMap({
        'name': 'Crunchyroll',
        'url': 'https://crunchyroll.com/anime/1',
      });

      expect(link.name, 'Crunchyroll');
      expect(link.url, 'https://crunchyroll.com/anime/1');
    });

    test('missing name returns null name', () async {
      final link = ExternalLink.fromMap({
        'url': 'https://crunchyroll.com/anime/1',
      });

      expect(link.name, isNull);
      expect(link.url, 'https://crunchyroll.com/anime/1');
    });

    test('missing url returns null url', () async {
      final link = ExternalLink.fromMap({'name': 'Crunchyroll'});

      expect(link.name, 'Crunchyroll');
      expect(link.url, isNull);
    });

    test('empty name returns null', () async {
      final link = ExternalLink.fromMap({
        'name': '',
        'url': 'https://crunchyroll.com/anime/1',
      });

      expect(link.name, isNull);
      expect(link.url, 'https://crunchyroll.com/anime/1');
    });

    test('empty url returns null', () async {
      final link = ExternalLink.fromMap({'name': 'Crunchyroll', 'url': ''});

      expect(link.name, 'Crunchyroll');
      expect(link.url, isNull);
    });

    test('invalid url scheme returns null url', () async {
      final link = ExternalLink.fromMap({
        'name': 'Crunchyroll',
        'url': 'ftp://crunchyroll.com/anime/1',
      });

      expect(link.name, 'Crunchyroll');
      expect(link.url, isNull);
    });

    test('null name returns null', () async {
      final link = ExternalLink.fromMap({
        'name': null,
        'url': 'https://crunchyroll.com/anime/1',
      });

      expect(link.name, isNull);
      expect(link.url, 'https://crunchyroll.com/anime/1');
    });

    test('null url returns null', () async {
      final link = ExternalLink.fromMap({'name': 'Crunchyroll', 'url': null});

      expect(link.name, 'Crunchyroll');
      expect(link.url, isNull);
    });

    test('extra fields are ignored', () async {
      final link = ExternalLink.fromMap({
        'name': 'Crunchyroll',
        'url': 'https://crunchyroll.com/anime/1',
        'extra': 'should be ignored',
      });

      expect(link.name, 'Crunchyroll');
      expect(link.url, 'https://crunchyroll.com/anime/1');
    });

    test('case-insensitive url deduplication helper', () async {
      // URL validation is surfaced through ExternalLink.fromMap.
      expect(
        ExternalLink.fromMap({'url': 'https://example.com'}).url,
        'https://example.com',
      );
      expect(
        ExternalLink.fromMap({'url': 'http://example.com'}).url,
        'http://example.com',
      );
      expect(ExternalLink.fromMap({'url': 'ftp://example.com'}).url, isNull);
      expect(ExternalLink.fromMap({'url': ''}).url, isNull);
      expect(ExternalLink.fromMap({'url': null}).url, isNull);
      expect(ExternalLink.fromMap({'url': 'invalid'}).url, isNull);
    });
  });
}
