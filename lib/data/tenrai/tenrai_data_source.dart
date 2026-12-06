import 'package:http/http.dart' as http;

import '../../models/anime.dart';
import '../../models/anime_details.dart';
import '../anime_data_source.dart';
import '../anime_exception.dart';
import '../rate_limited_client.dart';

/// Everything specific to https://api.tenrai.org/v1 lives in this file.
/// No API key. Public limits are 4 requests/second and 120/minute per IP;
/// this stays below both.
class TenraiDataSource implements AnimeDataSource, AnimeDetailsSource, AnimeMovieSource {
  TenraiDataSource({
    http.Client? client,
    Duration minSpacing = const Duration(milliseconds: 350),
    DateTime Function()? clock,
  })  : _http = RateLimitedClient(
          client: client,
          minSpacing: minSpacing,
          maxPerMinute: 100,
        ),
        _now = clock ?? DateTime.now;

  final RateLimitedClient _http;
  final DateTime Function() _now;

  static const _days = [
    'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday',
  ];

  @override
  String get name => 'Tenrai';

  @override
  Future<List<Anime>> trending() => _list('seasons/now', {
        'order_by': 'members',
        'sort': 'desc',
        'limit': '5',
      });

  @override
  Future<List<Anime>> ongoing() => _list('top/anime', {
        'filter': 'airing',
        'limit': '12',
      });

  @override
  Future<List<Anime>> upcoming() => _list('seasons/upcoming', {
        'order_by': 'members',
        'sort': 'desc',
        'limit': '12',
      });

  /// Tenrai has no "new episodes" feed, so this uses the weekly schedule:
  /// popular airing shows whose slot was yesterday in Japan.
  @override
  Future<List<Anime>> recentlyAired() {
    final japan = _now().toUtc().add(const Duration(hours: 9));
    final yesterday = japan.weekday == 1 ? 7 : japan.weekday - 1;
    return _list(
      'schedules',
      {
        'filter': _days[yesterday - 1],
        'status': 'airing',
        'order_by': 'members',
        'sort': 'desc',
        'limit': '5',
      },
      weekday: yesterday,
    );
  }

  @override
  Future<List<Anime>> search(String query) => _list('anime', {
        'q': query,
        'limit': '25',
      });

  /// Anime movies, ordered by popularity (member count).
  ///
  /// Uses the Tenrai `type` filter (`type=movie`); the API does not verify
  /// regional availability, so results are the full catalogue of movies.
  @override
  Future<List<Anime>> movies() => _list('anime', {
        'type': 'movie',
        'order_by': 'members',
        'sort': 'desc',
        'limit': '25',
      });

  /// Full details for one anime. Uses GET /v1/anime/{id}, which is public
  /// (no key) and was checked against the live API. Its `sfw` flag does not
  /// apply, so adult titles are rejected here instead.
  @override
  Future<AnimeDetails> details(AnimeId id) async {
    if (id.source != AnimeIdSource.myAnimeList) {
      throw const AnimeException(
        AnimeErrorKind.unsupported,
        'Details are not available for this anime.',
      );
    }
    final uri = Uri.https('api.tenrai.org', '/v1/anime/${id.value}');
    final body = await _http.getJson(uri);
    final rawData = body is Map ? body['data'] : null;
    final data = rawData is Map<String, dynamic> ? Map<String, dynamic>.from(rawData) : null;
    final parsed = data is Map<String, dynamic> ? _parseDetails(data) : null;
    if (parsed == null) {
      throw const AnimeException(
        AnimeErrorKind.badData,
        'This anime could not be shown.',
      );
    }
    return parsed;
  }

  /// Streaming provider links from Tenrai.
  /// GET /v1/anime/{id}/streaming returns {data: [{name, url}, ...]}
  /// Names ignore capitalization and spacing; links are not checked for
  /// current availability or region.
  @override
  Future<List<ExternalLink>> streaming(AnimeId id) async {
    if (id.source != AnimeIdSource.myAnimeList) {
      throw const AnimeException(
        AnimeErrorKind.unsupported,
        'Streaming links are not available for this anime.',
      );
    }
    final uri = Uri.https('api.tenrai.org', '/v1/anime/${id.value}/streaming');
    final body = await _http.getJson(uri);
    final rawData = body is Map ? body['data'] : null;
    final links = <ExternalLink>[];
    if (rawData is! List) return links;
    for (final item in rawData) {
      if (item is! Map<String, dynamic>) continue;
      final name = _text(item['name']);
      final url = _url(item['url']);
      if (name != null && url != null) {
        links.add(ExternalLink(name: name, url: url));
      }
    }
    return links;
  }

  AnimeDetails? _parseDetails(Map<String, dynamic> json) {
    final id = json['mal_id'];
    final title = _text(json['title']) ?? _text(json['title_english']);
    if (id is! int || title == null || _isAdult(json)) return null;

    // Japanese title and alternative spellings, without duplicates.
    final seen = <String>{title};
    String? japanese = _text(json['title_japanese']);
    if (japanese != null) seen.add(japanese);
    final alternatives = <String>[];
    void addAlternative(String? text) {
      if (text != null && seen.add(text)) alternatives.add(text);
    }

    final titles = json['titles'];
    if (titles is List) {
      for (final entry in titles) {
        if (entry is! Map) continue;
        final text = _text(entry['title']);
        if (entry['type'] == 'Japanese' && text != null) {
          japanese ??= text;
          seen.add(text);
        } else {
          addAlternative(text);
        }
      }
    }
    for (final synonym in _strings(json['title_synonyms'])) {
      addAlternative(synonym);
    }

    final score = json['score'];
    final aired = json['aired'];
    final broadcast = json['broadcast'];
    final trailerJson = json['trailer'];

    final parsedTrailer = trailerJson is Map<String, dynamic>
        ? AnimeTrailer.fromMap(Map<String, dynamic>.from(trailerJson))
        : null;

    return AnimeDetails(
      id: AnimeId(AnimeIdSource.myAnimeList, id),
      title: title,
      titleJapanese: japanese,
      alternativeTitles: alternatives,
      imageUrl: _imageUrl(json['images']),
      synopsis: _text(json['synopsis']),
      background: _text(json['background']),
      type: _text(json['type']),
      status: _text(json['status']),
      episodes: _int(json['episodes']),
      score: score is num && score > 0 ? score.toDouble() : null,
      scoredBy: _int(json['scored_by']),
      rank: _int(json['rank']),
      popularity: _int(json['popularity']),
      members: _int(json['members']),
      ageRating: _text(json['rating']),
      source: _text(json['source']),
      duration: _text(json['duration']),
      aired: aired is Map ? _text(aired['string']) : null,
      season: _text(json['season']),
      year: _int(json['year']),
      broadcast: broadcast is Map ? _text(broadcast['string']) : null,
      genres: _names(json['genres']),
      themes: _names(json['themes']),
      studios: _names(json['studios']),
      trailer: parsedTrailer,
    );
  }

  /// Rated Rx, or tagged with an adult genre.
  static bool _isAdult(Map json) {
    final rating = _text(json['rating']);
    if (rating != null && rating.startsWith('Rx')) return true;
    final tags = [..._names(json['genres']), ..._names(json['explicit_genres'])];
    return tags.any((tag) {
      final lower = tag.toLowerCase();
      return lower == 'hentai' || lower == 'erotica';
    });
  }

  static String? _imageUrl(Object? images) {
    String? image;
    if (images is Map) {
      for (final format in ['webp', 'jpg']) {
        final set = images[format];
        if (set is Map) {
          image ??= _text(set['large_image_url']) ?? _text(set['image_url']);
        }
      }
    }
    return image;
  }

  static List<String> _names(Object? value) =>
      [if (value is List) for (final item in value) if (item is Map) ?_text(item['name'])];

  static List<String> _strings(Object? value) =>
      [if (value is List) for (final item in value) ?_text(item)];

  static int? _int(Object? value) => value is int ? value : null;

  Future<List<Anime>> _list(
    String path,
    Map<String, String> query, {
    int? weekday,
  }) async {
    final uri = Uri.https('api.tenrai.org', '/v1/$path', {...query, 'sfw': 'true'});
    final body = await _http.getJson(uri);
    final data = body is Map ? body['data'] : null;
    if (data is! List) {
      throw const AnimeException(
        AnimeErrorKind.badData,
        'The server sent an unexpected reply.',
      );
    }
    return [for (final item in data) ?_parse(item, weekday)];
  }

  /// Returns null for entries without an id or title.
  Anime? _parse(Object? json, int? weekday) {
    if (json is! Map) return null;
    final id = json['mal_id'];
    final title = _text(json['title_english']) ?? _text(json['title']);
    if (id is! int || title == null) return null;

    final image = _imageUrl(json['images']);

    final score = json['score'];
    final genres = json['genres'];
    final year = json['year'];
    final broadcast = json['broadcast'];
    return Anime(
      id: AnimeId(AnimeIdSource.myAnimeList, id),
      title: title,
      imageUrl: image,
      score: score is num && score > 0 ? score.toDouble() : null,
      genres: [
        if (genres is List)
          for (final genre in genres)
            if (genre is Map) ?_text(genre['name']),
      ],
      season: _text(json['season']),
      year: year is int ? year : null,
      broadcast: weekday == null
          ? null
          : BroadcastSlot(
              weekday: weekday,
              time: broadcast is Map ? _text(broadcast['time']) : null,
              timeZone: 'JST',
            ),
      type: _text(json['type']),
    );
  }

  static String? _text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;
}

  /// Parse a URL string safely, returning null for empty/invalid values.
  static String? _url(Object? value) =>
      value is String && value.isNotEmpty && _isValidUrl(value) ? value : null;

  /// Basic URL validation — must start with a valid scheme.
  static bool _isValidUrl(String url) {
    return url.startsWith('http://') || url.startsWith('https://');
  }
}
