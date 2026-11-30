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

TenraiDataSource source(
  Future<http.Response> Function(http.Request) handler,
) =>
    TenraiDataSource(
      client: MockClient(handler),
      minSpacing: Duration.zero,
    );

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
      final details = await source((_) async => single({
            'mal_id': 1,
            'title': 'Bare',
          })).details(_id);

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
      final details = await source((_) async => single(withFields({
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
          }))).details(_id);

      expect(details.title, 'Cowboy Bebop');
      expect(details.titleJapanese, isNull);
      expect(details.alternativeTitles, ['Bebop']);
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
      final details = await source((_) async => single(withFields({
            'synopsis': '   ',
            'background': '',
            'title_japanese': '  ',
          }))).details(_id);

      expect(details.synopsis, isNull);
      expect(details.background, isNull);
      expect(details.titleJapanese, isNull);
    });

    test('score of 0 or less is treated as unrated', () async {
      for (final score in [0, 0.0, -1]) {
        final details = await source((_) async => single(withFields({
              'score': score,
            }))).details(_id);
        expect(details.score, isNull, reason: 'score $score');
      }
    });

    test('falls back to the English title when the main title is missing',
        () async {
      final details = await source((_) async => single({
            'mal_id': 1,
            'title_english': 'English Only',
          })).details(_id);
      expect(details.title, 'English Only');
    });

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
          isA<AnimeException>()
              .having((e) => e.kind, 'kind', AnimeErrorKind.badData),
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
          isA<AnimeException>()
              .having((e) => e.kind, 'kind', AnimeErrorKind.unsupported),
        ),
      );
      expect(calls, 0);
    });
  });

  group('Adult content filtering', () {
    test('hides titles rated Rx', () async {
      await expectLater(
        source((_) async => single(withFields({
              'rating': 'Rx - Hentai',
            }))).details(_id),
        throwsA(isA<AnimeException>()),
      );
    });

    test('hides titles tagged Hentai in genres', () async {
      await expectLater(
        source((_) async => single(withFields({
              'genres': [
                {'name': 'Hentai'},
              ],
            }))).details(_id),
        throwsA(isA<AnimeException>()),
      );
    });

    test('hides titles tagged Erotica in explicit genres', () async {
      await expectLater(
        source((_) async => single(withFields({
              'explicit_genres': [
                {'name': 'Erotica'},
              ],
            }))).details(_id),
        throwsA(isA<AnimeException>()),
      );
    });

    test('keeps ordinary mature-rated titles', () async {
      final details = await source((_) async => single(withFields({
            'rating': 'R+ - Mild Nudity',
          }))).details(_id);
      expect(details.title, 'Cowboy Bebop');
    });
  });

  group('Repository details', () {
    test('asks only sources that support details', () async {
      final plain = FakeSource((_) => []);
      final repository = AnimeRepository([
        plain,
        DetailsFake((_) => []),
      ]);
      final details = await repository.details(_id);
      expect(details.title, 'Show 1');
      expect(plain.calls, isEmpty);
    });

    test('reports unsupported when no source can give details', () async {
      final repository = AnimeRepository([FakeSource((_) => [])]);
      await expectLater(
        repository.details(_id),
        throwsA(
          isA<AnimeException>()
              .having((e) => e.kind, 'kind', AnimeErrorKind.unsupported),
        ),
      );
    });
  });
}

