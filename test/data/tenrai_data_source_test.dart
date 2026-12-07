import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yuikal/data/anime_exception.dart';
import 'package:yuikal/data/tenrai/tenrai_data_source.dart';
import 'package:yuikal/models/anime.dart';

TenraiDataSource source(
  Future<http.Response> Function(http.Request) handler, {
  DateTime Function()? clock,
}) => TenraiDataSource(
  client: MockClient(handler),
  minSpacing: Duration.zero,
  clock: clock,
);

http.Response reply(List<Object> data) =>
    http.Response.bytes(utf8.encode(jsonEncode({'data': data})), 200);

const entry = {
  'mal_id': 1,
  'title': 'One',
  'score': 8.7,
  'genres': [
    {'name': 'Action'},
  ],
  'broadcast': {'time': '23:00'},
};

void main() {
  test('builds the request and converts the reply', () async {
    late Uri asked;
    final result = await source((request) async {
      asked = request.url;
      return reply([
        entry,
        {'title': 'No id'},
      ]);
    }).search('one');

    expect(asked.host, 'api.tenrai.org');
    expect(asked.path, '/v1/anime');
    expect(asked.queryParameters, {'q': 'one', 'limit': '25', 'sfw': 'true'});
    expect(result.single.id, const AnimeId(AnimeIdSource.myAnimeList, 1));
    expect(result.single.ratingAndGenre, '★ 8.7 · Action');
  });

  group('Anime type parsing', () {
    test('parses type "TV" from API response', () async {
      final result = await source(
        (_) async => reply([
          {...entry, 'type': 'TV'},
        ]),
      ).search('one');
      expect(result.single.type, 'TV');
      expect(result.single.isMovie, isFalse);
    });

    test('parses type "Movie" from API response', () async {
      final result = await source(
        (_) async => reply([
          {...entry, 'type': 'Movie'},
        ]),
      ).search('one');
      expect(result.single.type, 'Movie');
      expect(result.single.isMovie, isTrue);
    });

    test('handles missing type (null)', () async {
      final result = await source(
        (_) async => reply([
          {...entry},
        ]),
      ).search('one');
      expect(result.single.type, isNull);
      expect(result.single.isMovie, isFalse);
    });

    test('handles invalid type (non-string)', () async {
      final result = await source(
        (_) async => reply([
          {...entry, 'type': 123},
        ]),
      ).search('one');
      expect(result.single.type, isNull);
      expect(result.single.isMovie, isFalse);
    });

    test('handles blank type string', () async {
      final result = await source(
        (_) async => reply([
          {...entry, 'type': '   '},
        ]),
      ).search('one');
      expect(result.single.type, isNull);
      expect(result.single.isMovie, isFalse);
    });
  });

  group('Movie discovery', () {
    test('movies() sends type=movie filter', () async {
      late Uri asked;
      final result = await source((request) async {
        asked = request.url;
        return reply([entry]);
      }).movies();
      expect(asked.queryParameters['type'], 'movie');
      expect(result, hasLength(1));
    });
  });

  test("asks for yesterday's schedule in Japan time", () async {
    late Uri asked;
    final result = await source(
      (request) async {
        asked = request.url;
        return reply([entry]);
      },
      // Saturday 20:00 UTC is already Sunday in Japan.
      clock: () => DateTime.utc(2026, 11, 28, 20),
    ).recentlyAired();

    expect(asked.queryParameters['filter'], 'saturday');
    expect(result.single.broadcast!.label, 'Airs Saturdays · 23:00 JST');
  });

  test('retries once after "429 Too Many Requests"', () async {
    var calls = 0;
    final result = await source((request) async {
      calls++;
      return calls == 1
          ? http.Response('', 429, headers: {'retry-after': '0'})
          : reply([entry]);
    }).search('one');
    expect(result, hasLength(1));
    expect(calls, 2);
  });

  test('reports server errors and bad replies as AnimeException', () async {
    for (final response in [http.Response('', 500), http.Response('[]', 200)]) {
      await expectLater(
        source((_) async => response).search('one'),
        throwsA(isA<AnimeException>()),
      );
    }
  });

  group('streaming()', () {
    test('parses valid streaming response with provider links', () async {
      late Uri asked;
      final result = await source((request) async {
        asked = request.url;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'data': [
                {
                  'name': 'Crunchyroll',
                  'url': 'https://crunchyroll.com/anime/1',
                },
                {'name': 'Netflix', 'url': 'https://netflix.com/anime/1'},
                {'name': 'HIDIVE', 'url': 'https://hidive.com/anime/1'},
              ],
            }),
          ),
          200,
        );
      }).streaming(const AnimeId(AnimeIdSource.myAnimeList, 1));

      expect(asked.host, 'api.tenrai.org');
      expect(asked.path, '/v1/anime/1/streaming');
      expect(result, hasLength(3));
      expect(result[0].name, 'Crunchyroll');
      expect(result[0].url, 'https://crunchyroll.com/anime/1');
      expect(result[1].name, 'Netflix');
      expect(result[1].url, 'https://netflix.com/anime/1');
      expect(result[2].name, 'HIDIVE');
      expect(result[2].url, 'https://hidive.com/anime/1');
    });

    test('handles empty data list', () async {
      late Uri asked;
      final result = await source((request) async {
        asked = request.url;
        return http.Response.bytes(utf8.encode(jsonEncode({'data': []})), 200);
      }).streaming(const AnimeId(AnimeIdSource.myAnimeList, 1));

      expect(asked.host, 'api.tenrai.org');
      expect(asked.path, '/v1/anime/1/streaming');
      expect(result, isEmpty);
    });

    test('handles malformed response without data field', () async {
      late Uri asked;
      final result = await source((request) async {
        asked = request.url;
        return http.Response.bytes(
          utf8.encode(jsonEncode({'something': 'else'})),
          200,
        );
      }).streaming(const AnimeId(AnimeIdSource.myAnimeList, 1));

      expect(asked.host, 'api.tenrai.org');
      expect(asked.path, '/v1/anime/1/streaming');
      expect(result, isEmpty);
    });

    test('handles null name fields gracefully', () async {
      late Uri asked;
      final result = await source((request) async {
        asked = request.url;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'data': [
                {'name': null, 'url': 'https://crunchyroll.com/anime/1'},
                {'name': '', 'url': 'https://netflix.com/anime/1'},
              ],
            }),
          ),
          200,
        );
      }).streaming(const AnimeId(AnimeIdSource.myAnimeList, 1));

      expect(asked.host, 'api.tenrai.org');
      expect(asked.path, '/v1/anime/1/streaming');
      expect(result, hasLength(2));
      expect(result[0].name, isNull);
      expect(result[0].url, 'https://crunchyroll.com/anime/1');
      expect(result[1].name, isNull);
      expect(result[1].url, 'https://netflix.com/anime/1');
    });

    test('handles malformed URL fields gracefully', () async {
      late Uri asked;
      final result = await source((request) async {
        asked = request.url;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'data': [
                {'name': 'Crunchyroll', 'url': 'ftp://bad.url'},
                {'name': 'Netflix', 'url': 'https://good.url'},
              ],
            }),
          ),
          200,
        );
      }).streaming(const AnimeId(AnimeIdSource.myAnimeList, 1));

      expect(asked.host, 'api.tenrai.org');
      expect(asked.path, '/v1/anime/1/streaming');
      expect(result, hasLength(2));
      expect(result[0].url, isNull); // invalid scheme
      expect(result[1].url, 'https://good.url');
    });
  });
}
