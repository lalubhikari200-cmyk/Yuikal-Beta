import '../models/anime.dart';
import '../models/anime_details.dart';
import 'anime_data_source.dart';
import 'anime_exception.dart';

/// The only door to anime data for the screens.
///
/// Order of attempts: fresh cache, then each data source in turn, then an
/// older cached copy. The cache lasts only while the app is open, lives in
/// memory only and holds public anime lists, never user data.
///
/// Identical requests that are already running share one network call, and a
/// failure or an empty list is never remembered as fresh, so Retry always
/// asks the server again.
class AnimeRepository {
  AnimeRepository(
    List<AnimeDataSource> sources, {
    this.freshFor = const Duration(minutes: 5),
    this.usableFor = const Duration(hours: 24),
    DateTime Function()? clock,
  })  : assert(sources.isNotEmpty),
        _sources = List.unmodifiable(sources),
        _now = clock ?? DateTime.now;

  final List<AnimeDataSource> _sources;
  final Duration freshFor;
  final Duration usableFor;
  final DateTime Function() _now;
  final _cache = <String, (DateTime, List<Anime>)>{};
  final _inFlight = <String, Future<List<Anime>>>{};

  Future<List<Anime>> trending() => _load('trending', (s) => s.trending());
  Future<List<Anime>> ongoing() => _load('ongoing', (s) => s.ongoing());
  Future<List<Anime>> upcoming() => _load('upcoming', (s) => s.upcoming());
  Future<List<Anime>> recentlyAired() =>
      _load('recentlyAired', (s) => s.recentlyAired());
  Future<List<Anime>> search(String query) {
    final text = query.trim();
    return _load('search:${text.toLowerCase()}', (s) => s.search(text));
  }

  /// Anime movies, when the configured source supports them.
  Future<List<Anime>> movies() async {
    final movieSources = _sources.whereType<AnimeMovieSource>().toList();
    if (movieSources.isEmpty) {
      throw const AnimeException(
        AnimeErrorKind.unsupported,
        'Movies are not available.',
      );
    }
    return _load(
      'movies',
      (s) => (s as AnimeMovieSource).movies(),
      sources: movieSources.cast<AnimeDataSource>(),
    );
  }

  /// Details are not cached: the screen loads them once per visit.
  Future<AnimeDetails> details(AnimeId id) async {
    AnimeException? failure;
    for (final source in _sources.whereType<AnimeDetailsSource>()) {
      try {
        return await source.details(id);
      } on AnimeException catch (error) {
        if (failure == null || failure.kind == AnimeErrorKind.unsupported) {
          failure = error;
        }
      } catch (_) {
        failure ??= const AnimeException(
          AnimeErrorKind.badData,
          'Something went wrong while loading.',
        );
      }
    }
    throw failure ??
        const AnimeException(
          AnimeErrorKind.unsupported,
          'Details are not available for this anime.',
        );
  }

  /// Streaming provider links from the configured source.
  Future<List<ExternalLink>> streaming(AnimeId id) async {
    for (final source in _sources) {
      try {
        if (source is AnimeDetailsSource) {
          return await source.streaming(id);
        }
      } on AnimeException {
        // unsupported is less useful; continue to next source or rethrow
        rethrow;
      } catch (_) {
        // ignore; fall through
      }
    }
    throw const AnimeException(
      AnimeErrorKind.unsupported,
      'Streaming links are not available.',
    );
  }

  Future<List<Anime>> _load(
    String key,
    Future<List<Anime>> Function(AnimeDataSource source) request, {
    List<AnimeDataSource>? sources,
  }) async {
    final cached = _cache[key];
    if (cached != null && _now().difference(cached.$1) < freshFor) {
      return cached.$2;
    }

    // Two screens asking for the same list at once share one request.
    final running = _inFlight[key];
    if (running != null) return running;

    final call = _fetch(key, request, sources ?? _sources);
    _inFlight[key] = call;
    try {
      return await call;
    } finally {
      if (identical(_inFlight[key], call)) _inFlight.remove(key);
    }
  }

  Future<List<Anime>> _fetch(
    String key,
    Future<List<Anime>> Function(AnimeDataSource source) request,
    List<AnimeDataSource> sourceList,
  ) async {
    final cached = _cache[key];
    final isSearch = key.startsWith('search:');
    final older = cached != null && _now().difference(cached.$1) < usableFor
        ? cached.$2
        : null;

    AnimeException? failure;
    var gotEmpty = false;
    for (final source in sourceList) {
      try {
        final seen = <AnimeId>{};
        final result = List<Anime>.unmodifiable(
          (await request(source)).where((anime) => seen.add(anime.id)),
        );
        if (result.isEmpty && !isSearch) {
          // An empty Home list is more likely a server hiccup than the truth,
          // so the next source still gets its turn and the empty answer is
          // never remembered: Retry asks the server again.
          gotEmpty = true;
          continue;
        }
        _cache.remove(key);
        if (_cache.length >= 50) _cache.remove(_cache.keys.first);
        _cache[key] = (_now(), result);
        return result;
      } on AnimeException catch (error) {
        // "unsupported" is less useful to show than a real failure.
        if (failure == null || failure.kind == AnimeErrorKind.unsupported) {
          failure = error;
        }
      } catch (_) {
        // A bug in one data source must not stop the next one.
        failure ??= const AnimeException(
          AnimeErrorKind.badData,
          'Something went wrong while loading.',
        );
      }
    }

    if (older != null) return older;
    if (gotEmpty) return const <Anime>[];
    throw failure!;
  }
}
