import 'anime.dart';

/// Full information for one anime, from the single-anime endpoint.
///
/// Every field except [id] and [title] can be missing, so the screen must
/// hide empty values rather than show placeholders.
class AnimeDetails {
  const AnimeDetails({
    required this.id,
    required this.title,
    this.titleJapanese,
    this.alternativeTitles = const [],
    this.imageUrl,
    this.synopsis,
    this.background,
    this.type,
    this.status,
    this.episodes,
    this.score,
    this.scoredBy,
    this.rank,
    this.popularity,
    this.members,
    this.ageRating,
    this.source,
    this.duration,
    this.aired,
    this.season,
    this.year,
    this.broadcast,
    this.genres = const [],
    this.themes = const [],
    this.studios = const [],
  });

  final AnimeId id;
  final String title;
  final String? titleJapanese;

  /// English and other spellings, without duplicates of [title].
  final List<String> alternativeTitles;
  final String? imageUrl;
  final String? synopsis;

  /// Extra background text the API sometimes provides.
  final String? background;

  /// For example "TV", "Movie".
  final String? type;

  /// For example "Finished Airing", "Currently Airing".
  final String? status;

  /// Null when the number of episodes is not known yet.
  final int? episodes;

  /// Always on a 0-10 scale.
  final double? score;
  final int? scoredBy;
  final int? rank;
  final int? popularity;
  final int? members;

  /// For example "PG-13 - Teens 13 or older".
  final String? ageRating;

  /// For example "Manga", "Original".
  final String? source;

  /// For example "24 min per ep".
  final String? duration;

  /// Human-readable airing range, for example "Apr 3, 1998 to Apr 24, 1999".
  final String? aired;

  /// "winter", "spring", "summer" or "fall".
  final String? season;
  final int? year;

  /// For example "Saturdays at 01:00 (JST)".
  final String? broadcast;
  final List<String> genres;
  final List<String> themes;
  final List<String> studios;
}
