// The app's own anime model. It knows nothing about any particular API:
// each data source converts its replies into these classes.

/// Which catalogue an id belongs to.
enum AnimeIdSource {
  /// The value is what the Supabase schema stores for MyAnimeList ids.
  myAnimeList('jikan'),
  aniList('anilist');

  const AnimeIdSource(this.databaseValue);

  /// Matches the `provider` column in the database.
  final String databaseValue;
}

/// An id that stays meaningful when the API is changed.
class AnimeId {
  const AnimeId(this.source, this.value);

  final AnimeIdSource source;
  final int value;

  @override
  bool operator ==(Object other) =>
      other is AnimeId && other.source == source && other.value == value;

  @override
  int get hashCode => Object.hash(source, value);

  @override
  String toString() => '${source.databaseValue}:$value';
}

/// Weekly broadcast time.
class BroadcastSlot {
  const BroadcastSlot({required this.weekday, this.time, this.timeZone});

  /// 1 = Monday ... 7 = Sunday, like [DateTime.weekday].
  final int weekday;

  /// For example "23:00".
  final String? time;

  /// For example "JST".
  final String? timeZone;

  /// "Airs Fridays · 23:00 JST"
  String get label {
    const days = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
    ];
    final day = 'Airs ${days[weekday - 1]}s';
    if (time == null) return day;
    return '$day · ${[?time, ?timeZone].join(' ')}';
  }
}

class Anime {
  const Anime({
    required this.id,
    required this.title,
    this.imageUrl,
    this.score,
    this.genres = const [],
    this.season,
    this.year,
    this.broadcast,
    this.type,
  });

  final AnimeId id;
  final String title;
  final String? imageUrl;

  /// Always on a 0-10 scale. Data sources must convert other scales.
  final double? score;
  final List<String> genres;

  /// "winter", "spring", "summer" or "fall".
  final String? season;
  final int? year;
  final BroadcastSlot? broadcast;

  /// The media type reported by the API, for example "TV" or "Movie".
  /// Null when the source does not provide one.
  final String? type;

  /// True when this entry is an anime movie.
  bool get isMovie => type?.toLowerCase() == 'movie';

  String get ratingLabel => score == null ? 'Not rated' : '★ ${score!.toStringAsFixed(1)}';

  /// "★ 8.4 · Action"
  String get ratingAndGenre =>
      [ratingLabel, if (genres.isNotEmpty) genres.first].join(' · ');

  /// "Fall 2027 · Fantasy"
  String get releaseAndGenre {
    final name = season;
    final release = [
      if (name != null && name.isNotEmpty)
        '${name[0].toUpperCase()}${name.substring(1)}',
      if (year != null) '$year',
    ].join(' ');
    return [
      release.isEmpty ? 'Date TBA' : release,
      if (genres.isNotEmpty) genres.first,
    ].join(' · ');
  }
}
