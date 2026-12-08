import 'anime.dart';

/// Watch progress status stored in `watchlist_entries.status`.
///
/// Mirrors the database `watchlist_status_allowed` check constraint, with
/// [planning] as the database default.
enum WatchlistEntryStatus {
  planning('planning'),
  watching('watching'),
  completed('completed'),
  onHold('on_hold'),
  dropped('dropped');

  const WatchlistEntryStatus(this.databaseValue);

  /// Exact string stored in the `status` column of `watchlist_entries`.
  final String databaseValue;

  /// Parses a database status value, falling back to [planning] (the database
  /// default) when the value is missing or unknown.
  static WatchlistEntryStatus fromDatabaseValue(Object? value) {
    if (value is! String) return WatchlistEntryStatus.planning;
    final normalized = value.trim().toLowerCase();
    for (final status in WatchlistEntryStatus.values) {
      if (status.databaseValue == normalized) return status;
    }
    return WatchlistEntryStatus.planning;
  }
}

/// Typed representation of a row in `public.watchlist_entries`.
class WatchlistEntry {
  const WatchlistEntry({
    required this.provider,
    required this.providerAnimeId,
    this.status = WatchlistEntryStatus.planning,
    this.createdAt,
  });

  final AnimeIdSource provider;
  final int providerAnimeId;
  final WatchlistEntryStatus status;
  final DateTime? createdAt;

  /// Convenience identifier matching the rest of the app's anime models.
  AnimeId get animeId => AnimeId(provider, providerAnimeId);

  /// Parses a Supabase `watchlist_entries` row safely.
  ///
  /// Returns `null` when `provider` is unknown/missing or `provider_anime_id`
  /// is not a positive integer. Missing or unknown `status` values default to
  /// [WatchlistEntryStatus.planning], and invalid `created_at` values become
  /// `null`.
  static WatchlistEntry? tryFromMap(Map<String, dynamic> map) {
    final provider = _parseProvider(map['provider']);
    final animeId = map['provider_anime_id'];
    if (provider == null || animeId is! int || animeId <= 0) {
      return null;
    }

    return WatchlistEntry(
      provider: provider,
      providerAnimeId: animeId,
      status: WatchlistEntryStatus.fromDatabaseValue(map['status']),
      createdAt: _parseDateTime(map['created_at']),
    );
  }

  static AnimeIdSource? _parseProvider(Object? value) {
    if (value is! String) return null;
    for (final source in AnimeIdSource.values) {
      if (source.databaseValue == value) return source;
    }
    return null;
  }

  static DateTime? _parseDateTime(Object? value) {
    if (value is DateTime) return value;
    if (value is! String) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    return DateTime.tryParse(trimmed);
  }

  @override
  bool operator ==(Object other) =>
      other is WatchlistEntry &&
      other.provider == provider &&
      other.providerAnimeId == providerAnimeId &&
      other.status == status &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(provider, providerAnimeId, status, createdAt);

  @override
  String toString() =>
      'WatchlistEntry(provider: ${provider.databaseValue}, '
      'providerAnimeId: $providerAnimeId, '
      'status: ${status.databaseValue}, '
      'createdAt: $createdAt)';
}
