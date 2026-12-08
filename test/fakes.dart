import 'dart:async';

import 'package:yuikal/data/anime_data_source.dart';
import 'package:yuikal/data/supabase/episode_progress_service.dart';
import 'package:yuikal/data/supabase/watchlist_service.dart';
import 'package:yuikal/models/anime.dart';
import 'package:yuikal/models/anime_details.dart';
import 'package:yuikal/models/watchlist_entry.dart';

// Used only by tests. The app itself always uses a real data source.

Anime anime(int id, String title, {String? type}) => Anime(
      id: AnimeId(AnimeIdSource.myAnimeList, id),
      title: title,
      score: 8.7,
      genres: const ['Action'],
      type: type,
    );

class FakeSource implements AnimeDataSource {
  FakeSource(this.answer);

  /// Receives "trending", "ongoing", ... or `search:<text>`.
  final FutureOr<List<Anime>> Function(String request) answer;
  final calls = <String>[];

  Future<List<Anime>> _run(String request) async {
    calls.add(request);
    return answer(request);
  }

  @override
  String get name => 'Fake';
  @override
  Future<List<Anime>> trending() => _run('trending');
  @override
  Future<List<Anime>> ongoing() => _run('ongoing');
  @override
  Future<List<Anime>> upcoming() => _run('upcoming');
  @override
  Future<List<Anime>> recentlyAired() => _run('recentlyAired');
  @override
  Future<List<Anime>> search(String query) => _run('search:$query');
  @override
  Future<List<ExternalLink>> streaming(AnimeId id) async {
    return <ExternalLink>[];
  }
}

/// A source that also supports details. Returns `"Show <id>"` unless overridden.
class DetailsFake extends FakeSource implements AnimeDetailsSource {
  DetailsFake(super.answer, {this.onDetails, this.onStreaming});

  final Future<AnimeDetails> Function(AnimeId id)? onDetails;
  final Future<List<ExternalLink>> Function(AnimeId id)? onStreaming;

  @override
  Future<AnimeDetails> details(AnimeId id) async {
    final override = onDetails;
    if (override != null) return override(id);
    return AnimeDetails(id: id, title: 'Show ${id.value}');
  }

  @override
  Future<List<ExternalLink>> streaming(AnimeId id) async {
    final override = onStreaming;
    if (override != null) return override(id);
    return <ExternalLink>[];
  }
}

/// Holds the "signed-in user id". Set it to null to simulate signed-out.
class FakeSession {
  String? id;
}

/// In-memory stand-in for the `watchlist_entries` table, keyed by user id.
class FakeWatchlistStore implements WatchlistStore {
  final rows = <String, Set<AnimeId>>{};
  final entries = <String, Map<AnimeId, WatchlistEntry>>{};

  /// When set, the next call of that kind fails with this error.
  Object? fetchError;
  Object? writeError;

  /// When set, writes wait until this completes (to test pending state).
  Completer<void>? writeGate;

  /// When set, fetches wait until this completes (to test account switches).
  Completer<void>? fetchGate;

  int fetchCalls = 0;
  int addCalls = 0;
  int removeCalls = 0;
  int updateStatusCalls = 0;
  String? lastUpdatedUserId;

  @override
  Future<List<WatchlistEntry>> fetch(String userId) async {
    fetchCalls++;
    final gate = fetchGate;
    if (gate != null) await gate.future;
    final error = fetchError;
    if (error != null) throw error;

    final result = <WatchlistEntry>[];
    final seen = <AnimeId>{};
    final userEntries = entries[userId];
    if (userEntries != null) {
      for (final entry in userEntries.values) {
        if (seen.add(entry.animeId)) result.add(entry);
      }
    }
    final userRows = rows[userId];
    if (userRows != null) {
      for (final id in userRows) {
        if (seen.add(id)) {
          result.add(
            WatchlistEntry(provider: id.source, providerAnimeId: id.value),
          );
        }
      }
    }
    return result;
  }

  @override
  Future<void> add(String userId, AnimeId id) async {
    addCalls++;
    final gate = writeGate;
    if (gate != null) await gate.future;
    final error = writeError;
    if (error != null) throw error;
    rows.putIfAbsent(userId, () => <AnimeId>{}).add(id);
    entries.putIfAbsent(userId, () => <AnimeId, WatchlistEntry>{}).putIfAbsent(
          id,
          () => WatchlistEntry(provider: id.source, providerAnimeId: id.value),
        );
  }

  @override
  Future<void> remove(String userId, AnimeId id) async {
    removeCalls++;
    final gate = writeGate;
    if (gate != null) await gate.future;
    final error = writeError;
    if (error != null) throw error;
    rows[userId]?.remove(id);
    entries[userId]?.remove(id);
  }

  @override
  Future<void> updateStatus(
    String userId,
    AnimeId id,
    WatchlistEntryStatus status,
  ) async {
    updateStatusCalls++;
    lastUpdatedUserId = userId;
    final gate = writeGate;
    if (gate != null) await gate.future;
    final error = writeError;
    if (error != null) throw error;

    final userEntries =
        entries.putIfAbsent(userId, () => <AnimeId, WatchlistEntry>{});
    final existing = userEntries[id];
    if (existing != null) {
      userEntries[id] = WatchlistEntry(
        provider: existing.provider,
        providerAnimeId: existing.providerAnimeId,
        status: status,
        createdAt: existing.createdAt,
      );
    } else if (rows[userId]?.contains(id) == true) {
      userEntries[id] = WatchlistEntry(
        provider: id.source,
        providerAnimeId: id.value,
        status: status,
      );
    }
  }
}

/// In-memory stand-in for the `episode_progress` table, keyed by user id
/// and anime id.
class FakeEpisodeProgressStore implements EpisodeProgressStore {
  /// completedEpisodes[userId][animeId] = set of completed episode numbers
  final completedEpisodes = <String, Map<AnimeId, Set<int>>>{};

  Object? fetchError;
  Object? writeError;
  Completer<void>? writeGate;
  Completer<void>? fetchGate;

  int fetchCalls = 0;
  int setCalls = 0;

  @override
  Future<Set<int>> fetch(String userId, AnimeId id) async {
    fetchCalls++;
    final gate = fetchGate;
    if (gate != null) await gate.future;
    final error = fetchError;
    if (error != null) throw error;
    return completedEpisodes[userId]?[id] ?? <int>{};
  }

  @override
  Future<void> setCompleted(
    String userId,
    AnimeId id,
    int episodeNumber,
    bool completed,
  ) async {
    setCalls++;
    final gate = writeGate;
    if (gate != null) await gate.future;
    final error = writeError;
    if (error != null) throw error;
    completedEpisodes
        .putIfAbsent(userId, () => <AnimeId, Set<int>>{})
        .putIfAbsent(id, () => <int>{});
    if (completed) {
      completedEpisodes[userId]![id]!.add(episodeNumber);
    } else {
      completedEpisodes[userId]![id]!.remove(episodeNumber);
    }
  }
}
