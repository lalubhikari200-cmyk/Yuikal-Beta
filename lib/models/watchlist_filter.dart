import 'anime.dart';
import 'anime_details.dart';
import 'watchlist_entry.dart';

/// Category filter for watchlist entries.
enum WatchlistCategoryFilter { all, anime, movies }

/// Sort order for watchlist entries.
enum WatchlistSort { recentlyAdded, titleAscending, highestScore }

/// Counts for watchlist categories and statuses, calculated consistently with
/// the active category and status filters.
class WatchlistCounts {
  const WatchlistCounts({
    required this.all,
    required this.anime,
    required this.movies,
    required this.byStatus,
  });

  /// Count of entries matching [WatchlistCategoryFilter.all] (for the active
  /// status filter, if any).
  final int all;

  /// Count of entries matching [WatchlistCategoryFilter.anime] (for the active
  /// status filter, if any).
  final int anime;

  /// Count of entries matching [WatchlistCategoryFilter.movies] (for the active
  /// status filter, if any).
  final int movies;

  /// Count per [WatchlistEntryStatus] (for the active category filter).
  /// Always contains every [WatchlistEntryStatus] value.
  final Map<WatchlistEntryStatus, int> byStatus;

  int get planning => byStatus[WatchlistEntryStatus.planning] ?? 0;
  int get watching => byStatus[WatchlistEntryStatus.watching] ?? 0;
  int get completed => byStatus[WatchlistEntryStatus.completed] ?? 0;
  int get onHold => byStatus[WatchlistEntryStatus.onHold] ?? 0;
  int get dropped => byStatus[WatchlistEntryStatus.dropped] ?? 0;

  /// Total entries across all statuses for the active category filter.
  int get allStatuses =>
      byStatus.values.fold<int>(0, (sum, count) => sum + count);

  int forCategory(WatchlistCategoryFilter category) {
    switch (category) {
      case WatchlistCategoryFilter.all:
        return all;
      case WatchlistCategoryFilter.anime:
        return anime;
      case WatchlistCategoryFilter.movies:
        return movies;
    }
  }

  int forStatus(WatchlistEntryStatus? status) =>
      status == null ? allStatuses : (byStatus[status] ?? 0);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! WatchlistCounts) return false;
    if (other.all != all || other.anime != anime || other.movies != movies) {
      return false;
    }
    for (final status in WatchlistEntryStatus.values) {
      if (other.byStatus[status] != byStatus[status]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    all,
    anime,
    movies,
    Object.hashAll([
      for (final status in WatchlistEntryStatus.values) byStatus[status],
    ]),
  );
}

/// Returns whether [details] belongs to the Movies category.
///
/// Matches the `Anime.isMovie` / `WatchlistScreen` rule: only entries with
/// resolved details whose `type` is `"movie"` (case-insensitive) are movies.
bool isMovieDetails(AnimeDetails details) =>
    details.type?.trim().toLowerCase() == 'movie';

/// Returns whether an entry with resolved [details] matches [category].
///
/// Unresolved entries (`details == null`) match [WatchlistCategoryFilter.all]
/// but are excluded from [WatchlistCategoryFilter.anime] and
/// [WatchlistCategoryFilter.movies] so they are never misclassified. Resolved
/// entries with a missing or non-movie `type` default to
/// [WatchlistCategoryFilter.anime].
bool matchesWatchlistCategory(
  AnimeDetails? details,
  WatchlistCategoryFilter category,
) {
  switch (category) {
    case WatchlistCategoryFilter.all:
      return true;
    case WatchlistCategoryFilter.anime:
      return details != null && !isMovieDetails(details);
    case WatchlistCategoryFilter.movies:
      return details != null && isMovieDetails(details);
  }
}

/// Returns whether [entry] matches both [category] and [status] (`null` = all).
bool matchesWatchlistFilter(
  WatchlistEntry entry, {
  AnimeDetails? details,
  WatchlistCategoryFilter category = WatchlistCategoryFilter.all,
  WatchlistEntryStatus? status,
}) {
  if (status != null && entry.status != status) return false;
  return matchesWatchlistCategory(details, category);
}

/// Returns a new list containing only the entries matching [category] and
/// [status] (`null` = all statuses).
List<WatchlistEntry> filterWatchlist(
  Iterable<WatchlistEntry> entries, {
  Map<AnimeId, AnimeDetails?> detailsById = const {},
  WatchlistCategoryFilter category = WatchlistCategoryFilter.all,
  WatchlistEntryStatus? status,
}) {
  return [
    for (final entry in entries)
      if (matchesWatchlistFilter(
        entry,
        details: detailsById[entry.animeId],
        category: category,
        status: status,
      ))
        entry,
  ];
}

/// Returns a new deterministically sorted list of [entries] using [sort].
///
/// Missing/unresolved details, empty titles, and null/NaN scores are handled
/// safely and placed last. Equal values fall back to deterministic tie-breakers
/// ending with `(provider, providerAnimeId)`.
List<WatchlistEntry> sortWatchlist(
  Iterable<WatchlistEntry> entries, {
  Map<AnimeId, AnimeDetails?> detailsById = const {},
  WatchlistSort sort = WatchlistSort.recentlyAdded,
}) {
  final sorted = List<WatchlistEntry>.from(entries);
  sorted.sort((a, b) => _compareEntries(a, b, detailsById, sort));
  return sorted;
}

/// Filters and sorts [entries] without mutating the input.
List<WatchlistEntry> queryWatchlist(
  Iterable<WatchlistEntry> entries, {
  Map<AnimeId, AnimeDetails?> detailsById = const {},
  WatchlistCategoryFilter category = WatchlistCategoryFilter.all,
  WatchlistEntryStatus? status,
  WatchlistSort sort = WatchlistSort.recentlyAdded,
}) {
  return sortWatchlist(
    filterWatchlist(
      entries,
      detailsById: detailsById,
      category: category,
      status: status,
    ),
    detailsById: detailsById,
    sort: sort,
  );
}

/// Computes category and status counts from [entries] and [detailsById].
///
/// Category counts (`all`, `anime`, `movies`) reflect [status] (`null` = all
/// statuses). Status counts (`byStatus`) reflect [category].
WatchlistCounts calculateWatchlistCounts(
  Iterable<WatchlistEntry> entries, {
  Map<AnimeId, AnimeDetails?> detailsById = const {},
  WatchlistCategoryFilter category = WatchlistCategoryFilter.all,
  WatchlistEntryStatus? status,
}) {
  var all = 0;
  var anime = 0;
  var movies = 0;
  final byStatus = <WatchlistEntryStatus, int>{
    for (final s in WatchlistEntryStatus.values) s: 0,
  };

  for (final entry in entries) {
    final details = detailsById[entry.animeId];
    if (status == null || entry.status == status) {
      all++;
      if (details != null) {
        if (isMovieDetails(details)) {
          movies++;
        } else {
          anime++;
        }
      }
    }
    if (matchesWatchlistCategory(details, category)) {
      byStatus[entry.status] = (byStatus[entry.status] ?? 0) + 1;
    }
  }

  return WatchlistCounts(
    all: all,
    anime: anime,
    movies: movies,
    byStatus: Map<WatchlistEntryStatus, int>.unmodifiable(byStatus),
  );
}

int _compareEntries(
  WatchlistEntry a,
  WatchlistEntry b,
  Map<AnimeId, AnimeDetails?> detailsById,
  WatchlistSort sort,
) {
  final aDetails = detailsById[a.animeId];
  final bDetails = detailsById[b.animeId];

  final primary = switch (sort) {
    WatchlistSort.recentlyAdded => _compareCreatedAtDesc(
      a.createdAt,
      b.createdAt,
    ),
    WatchlistSort.titleAscending => _compareTitlesAsc(aDetails, bDetails),
    WatchlistSort.highestScore => _compareScoresDesc(aDetails, bDetails),
  };
  if (primary != 0) return primary;

  if (sort == WatchlistSort.highestScore) {
    final titleOrder = _compareTitlesAsc(aDetails, bDetails);
    if (titleOrder != 0) return titleOrder;
  }

  return _compareIdentity(a, b);
}

int _compareCreatedAtDesc(DateTime? a, DateTime? b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return b.compareTo(a);
}

int _compareTitlesAsc(AnimeDetails? aDetails, AnimeDetails? bDetails) {
  final aTitle = _normalizedTitle(aDetails);
  final bTitle = _normalizedTitle(bDetails);
  if (aTitle == null && bTitle == null) return 0;
  if (aTitle == null) return 1;
  if (bTitle == null) return -1;

  final lowerOrder = aTitle.toLowerCase().compareTo(bTitle.toLowerCase());
  if (lowerOrder != 0) return lowerOrder;
  return aTitle.compareTo(bTitle);
}

int _compareScoresDesc(AnimeDetails? aDetails, AnimeDetails? bDetails) {
  final aScore = _validScore(aDetails?.score);
  final bScore = _validScore(bDetails?.score);
  if (aScore == null && bScore == null) return 0;
  if (aScore == null) return 1;
  if (bScore == null) return -1;
  return bScore.compareTo(aScore);
}

String? _normalizedTitle(AnimeDetails? details) {
  final title = details?.title.trim();
  if (title == null || title.isEmpty) return null;
  return title;
}

double? _validScore(double? score) {
  if (score == null || score.isNaN) return null;
  return score;
}

int _compareIdentity(WatchlistEntry a, WatchlistEntry b) {
  final providerOrder = a.provider.databaseValue.compareTo(
    b.provider.databaseValue,
  );
  if (providerOrder != 0) return providerOrder;
  return a.providerAnimeId.compareTo(b.providerAnimeId);
}
