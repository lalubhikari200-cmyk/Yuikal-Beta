import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/anime.dart';
import 'supabase_client.dart';

/// Shown when a signed-out user tries to use episode progress.
const episodeProgressSignInHint =
    'Sign in from the Profile tab to track episode progress.';

/// A problem the user can read. Safe to show in a SnackBar.
class EpisodeProgressException implements Exception {
  const EpisodeProgressException(this.message);

  final String message;

  /// Creates a [EpisodeProgressException] suitable for user-facing messages.
  /// Returns the error as-is if it is already an [EpisodeProgressException],
  /// otherwise returns a generic connection error.
  static EpisodeProgressException friendly(Object error) {
    if (error is EpisodeProgressException) return error;
    return const EpisodeProgressException(
      'Could not update episode progress. Check your connection and try again.',
    );
  }

  @override
  String toString() => 'EpisodeProgressException: $message';
}

/// Raw access to the `episode_progress` table.
///
/// Only [SupabaseEpisodeProgressStore] knows table and column names. Screens
/// use [EpisodeProgressService], which adds the signed-in check and friendly
/// errors.
abstract interface class EpisodeProgressStore {
  /// Returns the set of completed episode numbers for the given anime.
  Future<Set<int>> fetch(String userId, AnimeId id);

  /// Upserts a single episode's completion status.
  Future<void> setCompleted(
    String userId,
    AnimeId id,
    int episodeNumber,
    bool completed,
  );
}

/// Talks to Supabase. Row Level Security also limits every call to the
/// signed-in user's own rows; the explicit `user_id` filters are a second
/// layer.
class SupabaseEpisodeProgressStore implements EpisodeProgressStore {
  SupabaseEpisodeProgressStore({SupabaseClient? Function()? clientProvider})
      : _clientProvider = clientProvider ?? _defaultClientProvider;

  final SupabaseClient? Function() _clientProvider;

  static SupabaseClient? _defaultClientProvider() => supabaseClient;

  static const _table = 'episode_progress';

  SupabaseClient _client() {
    final client = _clientProvider();
    if (client == null) {
      throw const EpisodeProgressException(
        'Backend is not configured on this build.',
      );
    }
    return client;
  }

  @override
  Future<Set<int>> fetch(String userId, AnimeId id) async {
    final rows = await _client()
        .from(_table)
        .select('episode_number, is_completed')
        .eq('user_id', userId)
        .eq('provider', id.source.databaseValue)
        .eq('provider_anime_id', id.value);

    final completed = <int>{};
    for (final row in rows) {
      final num = row['episode_number'];
      final isCompleted = row['is_completed'];
      if (num is int && isCompleted == true) {
        completed.add(num);
      }
    }
    return completed;
  }

  @override
  Future<void> setCompleted(
    String userId,
    AnimeId id,
    int episodeNumber,
    bool completed,
  ) async {
    await _client().from(_table).upsert(
      {
        'user_id': userId,
        'provider': id.source.databaseValue,
        'provider_anime_id': id.value,
        'episode_number': episodeNumber,
        'is_completed': completed,
        'last_watched_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'user_id,provider,provider_anime_id,episode_number',
    );
  }
}

/// Where the episode progress loading is in its life cycle.
enum EpisodeProgressStatus { idle, loading, ready, error }

/// Episode progress operations and the in-memory set for the signed-in user
/// and a specific anime. Screens listen to it.
class EpisodeProgressService extends ChangeNotifier {
  EpisodeProgressService({
    required this.store,
    required this.userId,
    required this.animeId,
    this.totalEpisodes,
  });

  final EpisodeProgressStore store;
  final String? Function() userId;
  final AnimeId animeId;
  final int? totalEpisodes;

  final _completed = <int>{};
  final _pending = <int>{};
  bool _loaded = false;
  bool _loading = false;
  EpisodeProgressStatus _status = EpisodeProgressStatus.idle;
  String? _error;

  EpisodeProgressStatus get status => _status;

  /// Friendly message from the last failed load, or null.
  String? get errorMessage => _error;

  bool get isSignedIn => userId() != null;

  /// The set of completed episode numbers.
  Set<int> get completedEpisodes => Set.unmodifiable(_completed);

  /// True while a toggle for [episode] is still waiting for the server.
  bool isPending(int episode) => _pending.contains(episode);

  /// Number of completed episodes.
  int get watchedCount => _completed.length;

  /// Total episodes (null if unknown).
  int? get total => totalEpisodes;

  /// Progress percentage (0.0 to 1.0), or null if total is unknown.
  double? get progressPercent {
    final t = totalEpisodes;
    if (t == null || t <= 0) return null;
    return (_completed.length / t).clamp(0.0, 1.0);
  }

  /// Loads the signed-in user's episode progress into memory.
  /// Does nothing if already loaded or loading, unless [force] is true.
  /// When signed out, clears the in-memory set instead.
  Future<void> sync({bool force = false}) async {
    final uid = userId();
    if (uid == null) {
      clear();
      return;
    }
    if (!force && _loaded) return;
    if (_loading) return;

    _loading = true;
    _status = EpisodeProgressStatus.loading;
    _error = null;
    notifyListeners();

    try {
      final completed = await store.fetch(uid, animeId);
      if (userId() != uid) return; // signed out or switched
      _completed
        ..clear()
        ..addAll(completed);
      _loaded = true;
      _status = EpisodeProgressStatus.ready;
    } catch (_) {
      if (userId() != uid) return;
      _status = EpisodeProgressStatus.error;
      _error = 'Could not load episode progress. Check your connection and try again.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Forgets the in-memory set. Call on sign-out.
  void clear() {
    _completed.clear();
    _pending.clear();
    _loaded = false;
    _loading = false;
    _status = EpisodeProgressStatus.idle;
    _error = null;
    notifyListeners();
  }

  /// Toggles the completion status of an episode. Shows the change at once
  /// and rolls back if the server refuses it. Taps while a request for the
  /// same episode is pending are ignored.
  /// Throws [EpisodeProgressException] on failure.
  Future<void> toggleEpisode(int episodeNumber, bool completed) async {
    final uid = _requireUser();
    if (_pending.contains(episodeNumber)) return;

    _pending.add(episodeNumber);
    final wasCompleted = _completed.contains(episodeNumber);
    // Optimistic update
    if (completed) {
      _completed.add(episodeNumber);
    } else {
      _completed.remove(episodeNumber);
    }
    notifyListeners();

    try {
      await store.setCompleted(uid, animeId, episodeNumber, completed);
    } catch (_) {
      // Roll back
      if (userId() == uid) {
        if (wasCompleted) {
          _completed.add(episodeNumber);
        } else {
          _completed.remove(episodeNumber);
        }
      }
      rethrow;
    } finally {
      _pending.remove(episodeNumber);
      notifyListeners();
    }
  }

  String _requireUser() {
    final id = userId();
    if (id == null) {
      throw const EpisodeProgressException(
        'Sign in to track episode progress.',
      );
    }
    return id;
  }

  /// Never shows raw server or network text to the user.
  static EpisodeProgressException friendly(Object error) {
    if (error is EpisodeProgressException) return error;
    return const EpisodeProgressException(
      'Could not update episode progress. Check your connection and try again.',
    );
  }
}
