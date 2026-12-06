import 'package:flutter_test/flutter_test.dart';
import 'package:yuikal/models/anime.dart';

void main() {
  group('Anime model', () {
    test('constructor works without type (backward compatible)', () {
      final anime = Anime(
        id: const AnimeId(AnimeIdSource.myAnimeList, 1),
        title: 'Cowboy Bebop',
      );
      expect(anime.type, isNull);
      expect(anime.isMovie, isFalse);
    });

    test('constructor accepts type field', () {
      final anime = Anime(
        id: const AnimeId(AnimeIdSource.myAnimeList, 1),
        title: 'Spirited Away',
        type: 'Movie',
      );
      expect(anime.type, 'Movie');
      expect(anime.isMovie, isTrue);
    });

    test('isMovie is case-insensitive', () {
      final anime = Anime(
        id: const AnimeId(AnimeIdSource.myAnimeList, 1),
        title: 'Test',
        type: 'movie',
      );
      expect(anime.isMovie, isTrue);
    });

    test('isMovie is false for TV type', () {
      final anime = Anime(
        id: const AnimeId(AnimeIdSource.myAnimeList, 1),
        title: 'Test',
        type: 'TV',
      );
      expect(anime.isMovie, isFalse);
    });

    test('existing Anime properties remain unchanged', () {
      final anime = Anime(
        id: const AnimeId(AnimeIdSource.myAnimeList, 1),
        title: 'Test',
        imageUrl: 'https://example.com/img.jpg',
        score: 8.5,
        genres: const ['Action', 'Sci-Fi'],
        season: 'spring',
        year: 2024,
      );
      expect(anime.id, const AnimeId(AnimeIdSource.myAnimeList, 1));
      expect(anime.title, 'Test');
      expect(anime.imageUrl, 'https://example.com/img.jpg');
      expect(anime.score, 8.5);
      expect(anime.genres, ['Action', 'Sci-Fi']);
      expect(anime.season, 'spring');
      expect(anime.year, 2024);
      expect(anime.type, isNull);
    });
  });
}
