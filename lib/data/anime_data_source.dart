import '../models/anime.dart';
import '../models/anime_details.dart';

/// The contract every anime API must fulfil.
///
/// To add a new API: create a class that implements this, then list it in
/// `create_repository.dart`. No screen needs to change.
///
/// Rules: return [Anime] objects, hide adult titles, respect the API's own
/// rate limits, and throw `AnimeException` on failure (use the
/// `unsupported` kind for a list the API cannot provide).
abstract interface class AnimeDataSource {
  String get name;

  Future<List<Anime>> trending();
  Future<List<Anime>> ongoing();
  Future<List<Anime>> upcoming();
  Future<List<Anime>> recentlyAired();
  Future<List<Anime>> search(String query);

  /// Returns streaming provider links from the data source.
  /// Implementations may return an empty list if streaming data is not available.
  Future<List<ExternalLink>> streaming(AnimeId id);
}


/// Optional extra for sources that can return one anime in full.
///
/// Kept separate from [AnimeDataSource] so existing sources do not have to
/// change. The repository only asks sources that implement it.
abstract interface class AnimeDetailsSource {
  /// Throws `AnimeException` if the anime is not found or not allowed.
  Future<AnimeDetails> details(AnimeId id);

  /// Returns streaming provider links from the data source.
  /// Implementations may return an empty list if streaming data is not available.
  Future<List<ExternalLink>> streaming(AnimeId id);
}

/// Optional extra for sources that can list anime movies.
///
/// Kept separate from [AnimeDataSource] so existing sources do not have to
/// change. The repository only asks sources that implement it.
abstract interface class AnimeMovieSource implements AnimeDataSource {
  /// Returns anime whose media type is "Movie".
  /// Throws `AnimeException` on failure.
  Future<List<Anime>> movies();
}
